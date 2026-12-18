# Reprise du contenu des projets dans la structure en sections
# (accroche + rich texts objectif / description / résultat).
#
#   bin/rails "projets:restaurer_textes[db/backups/xxx.dump]"
#     Relit l'ancienne colonne description dans un dump (format custom,
#     bin/backup-prod) et la remet dans le rich text description, une ligne par
#     paragraphe. Déduit l'accroche si elle est vide.
#
#   bin/rails projets:deduire_accroches
#     Déduit l'accroche des projets qui n'en ont pas, depuis le rich text
#     description.
#
# Sans FORCE=1, rien de ce qui est déjà rempli n'est écrasé. DRY_RUN=1 affiche
# ce qui serait fait sans rien enregistrer.
module ProjetsTextes
  module_function

  ACCROCHE_MAX = 160

  def deduire_accroche(texte)
    phrase = texte.to_s.squish.split(/(?<=[.!?])\s+/).first.to_s
    phrase = phrase.sub(/\A(voici|voilà)\s+/i, "")
    phrase = phrase[0].to_s.upcase + phrase[1..].to_s
    phrase.truncate(ACCROCHE_MAX, separator: " ")
  end

  def paragraphes_html(texte)
    texte.to_s.lines.map(&:strip).reject(&:empty?)
         .map { |ligne| "<p>#{ERB::Util.html_escape(ligne)}</p>" }
         .join
  end

  # Lit les lignes de la table projets dans un dump au format custom.
  # Renvoie un tableau de hashes { "id" => ..., "titre" => ..., "description" => ... }.
  def lire_dump(chemin)
    abort "Dump introuvable : #{chemin}" unless File.exist?(chemin)

    sql = IO.popen(["pg_restore", "--data-only", "--table=projets", "--file=-", chemin], &:read)
    abort "pg_restore a échoué sur #{chemin}" unless $?.success?

    entete = sql.match(/^COPY public\.projets \((.+?)\) FROM stdin;$/)
    abort "Table projets absente du dump" unless entete

    colonnes = entete[1].split(", ").map { |c| c.delete('"') }
    abort "Le dump ne contient pas l'ancienne colonne description" unless colonnes.include?("description")

    bloc = sql[entete.end(0)..].split("\n\\.\n").first.to_s
    bloc.split("\n").reject(&:empty?).map do |ligne|
      colonnes.zip(ligne.split("\t", -1).map { |valeur| decoder_copy(valeur) }).to_h
    end
  end

  # Décode une valeur au format texte de COPY (\N = NULL, échappements \n \t \\).
  def decoder_copy(valeur)
    return nil if valeur == "\\N"

    valeur.gsub(/\\(.)/) do
      { "n" => "\n", "t" => "\t", "r" => "\r", "\\" => "\\" }.fetch(Regexp.last_match(1), Regexp.last_match(1))
    end
  end

  def force? = ENV["FORCE"] == "1"
  def dry_run? = ENV["DRY_RUN"] == "1"
end

namespace :projets do
  desc "Remet les anciennes descriptions d'un dump dans les rich texts et déduit les accroches"
  task :restaurer_textes, [:dump] => :environment do |_t, args|
    abort 'Usage : bin/rails "projets:restaurer_textes[chemin/du.dump]"' if args[:dump].blank?

    lignes = ProjetsTextes.lire_dump(args[:dump])
    puts "#{lignes.size} projet(s) dans le dump#{' (DRY_RUN)' if ProjetsTextes.dry_run?}"

    lignes.each do |ligne|
      # Le titre est unique et stable d'une base à l'autre, pas l'id.
      projet = Projet.find_by(titre: ligne["titre"]) || Projet.find_by(slug: ligne["slug"])
      unless projet
        puts "  ✗ #{ligne['titre']} : absent de la base, ignoré"
        next
      end

      changements = []
      if projet.description.blank? || ProjetsTextes.force?
        projet.description = ProjetsTextes.paragraphes_html(ligne["description"])
        changements << "description"
      end
      if projet.accroche.blank? || ProjetsTextes.force?
        projet.accroche = ProjetsTextes.deduire_accroche(ligne["description"])
        changements << "accroche"
      end

      if changements.empty?
        puts "  = #{projet.titre} : déjà rempli (FORCE=1 pour écraser)"
        next
      end

      projet.save! unless ProjetsTextes.dry_run?
      puts "  ✓ #{projet.titre} : #{changements.join(' + ')} → « #{projet.accroche} »"
    end
  end

  desc "Déduit l'accroche des projets qui n'en ont pas, depuis leur description"
  task deduire_accroches: :environment do
    Projet.with_rich_text_description.find_each do |projet|
      next if projet.accroche.present? && !ProjetsTextes.force?

      accroche = ProjetsTextes.deduire_accroche(projet.description.to_plain_text)
      next puts("  ✗ #{projet.titre} : description vide") if accroche.blank?

      projet.update!(accroche: accroche) unless ProjetsTextes.dry_run?
      puts "  ✓ #{projet.titre} → « #{accroche} »"
    end
  end
end
