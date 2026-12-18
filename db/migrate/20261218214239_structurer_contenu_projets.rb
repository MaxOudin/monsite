# Le contenu d'un projet passe d'un seul texte brut (colonne description) à une
# structure en sections : accroche (texte court), objectif, description et
# résultat (rich text Action Text). Le texte existant est repris tel quel dans
# le rich text description, une ligne = un paragraphe ; l'accroche est
# pré-remplie avec la première phrase.
class StructurerContenuProjets < ActiveRecord::Migration[8.1]
  def up
    add_column :projets, :accroche, :string

    select_rows("SELECT id, description FROM projets").each do |id, texte|
      now = Time.current
      execute <<~SQL.squish
        INSERT INTO action_text_rich_texts (name, body, record_type, record_id, created_at, updated_at)
        VALUES ('description', #{quote(paragraphes_html(texte))}, 'Projet', #{id.to_i}, #{quote(now)}, #{quote(now)})
      SQL
      execute "UPDATE projets SET accroche = #{quote(premiere_phrase(texte))} WHERE id = #{id.to_i}"
    end

    remove_column :projets, :description
  end

  def down
    add_column :projets, :description, :text

    select_rows(<<~SQL.squish).each do |id, body|
      SELECT record_id, body FROM action_text_rich_texts
      WHERE record_type = 'Projet' AND name = 'description'
    SQL
      texte = ActionText::Fragment.wrap(body.to_s).to_plain_text
      execute "UPDATE projets SET description = #{quote(texte)} WHERE id = #{id.to_i}"
    end

    execute "UPDATE projets SET description = titre WHERE description IS NULL OR description = ''"
    execute "DELETE FROM action_text_rich_texts WHERE record_type = 'Projet'"
    change_column_null :projets, :description, false
    remove_column :projets, :accroche
  end

  private

  def quote(value)
    connection.quote(value)
  end

  def paragraphes_html(texte)
    texte.to_s.lines.map(&:strip).reject(&:empty?)
         .map { |ligne| "<p>#{ERB::Util.html_escape(ligne)}</p>" }
         .join
  end

  def premiere_phrase(texte)
    phrase = texte.to_s.strip.split(/(?<=[.!?])\s/).first.to_s.squish
    phrase.truncate(160, separator: " ")
  end
end
