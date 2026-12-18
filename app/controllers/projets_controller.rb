class ProjetsController < ApplicationController
  include Searchable

  before_action :authenticate_user!, except: %i[index show]
  before_action :set_projet, only: %i[show edit update destroy]
  before_action :set_outils, only: %i[new edit create update]

  def index
    @projets = policy_scope(Projet).ordered
    query = active_search_query
    @projets = @projets.search_projets(query) if query
  end

  def show
    return unless @projet

    @previous_projet, @next_projet = @projet.neighbors
  end

  def new
    @projet = Projet.new
    authorize @projet
  end

  def edit; end

  def create
    @projet = Projet.new(projet_params)
    authorize @projet
    if @projet.save
      flash[:notice] = "Projet créé avec succès"
      redirect_to projet_path(@projet)
    else
      flash[:error] = "Projet non créé, veuillez réessayer"
      render :new
    end
  end

  def update
    if @projet.update(projet_params)
      redirect_to projet_path(@projet), notice: "Projet modifié avec succès"
    else
      flash[:error] = "Projet non modifié, veuillez réessayer"
      render :edit
    end
  end

  def destroy
    if @projet.destroy
      flash[:notice] = "Projet supprimé avec succès"
      redirect_to projets_path, status: :see_other
    else
      flash[:error] = "Projet non supprimé, veuillez réessayer"
      render :show, status: :unprocessable_content
    end
  end

  private

  def projet_params
    params.require(:projet).permit(
      :titre,
      :type_projet,
      :accroche,
      :objectif,
      :description,
      :resultat,
      :image_url,
      :image_url_alt,
      :date_debut,
      :date_fin,
      :client,
      :projet_lien,
      :github_lien,
      :couleur,
      outil_ids: []
    )
  end

  def set_projet
    @projet = Projet.includes(:outils).friendly.find(params[:id])
    authorize @projet
  rescue ActiveRecord::RecordNotFound
    flash[:error] = "Projet non trouvé"
    redirect_to projets_path
  end

  def set_outils_projet
    return unless @projet.present? && OutilsProjet.find(@projet).present?

    @outils_projet = OutilsProjet.where(projet_id: @projet.id)
  end

  def set_outils
    @outils_projet = OutilsProjet.new
    @outils = Outil.all.order(nom: :asc)
  end
end
