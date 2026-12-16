module Admin
  class PublicationsController < BaseController
    before_action :require_admin_write!, except: %i[index preview]
    before_action :load_publication, only: %i[edit update destroy preview]

    def index
      @publications = Publication.with_credits.order(updated_at: :desc)
      @feature = Publication.published.headline
    end

    def new
      @publication = Publication.new
      render :editor
    end

    def create
      @publication = Publication.new
      save_article
    end

    def edit
      render :editor
    end

    def update
      save_article
    end

    def preview
      @preview = true
      response.headers["X-Robots-Tag"] = "noindex"
      no_store
      render "press/article", layout: "lab"
    end

    def destroy
      @publication.destroy!
      redirect_to admin_publications_path, notice: "Article supprimé.", status: :see_other
    end

    private

    def load_publication
      @publication = Publication.find(params[:id])
    end

    def save_article
      # Replacing the authors of a persisted article writes to the join table immediately.
      Publication.transaction do
        @publication.assign_attributes(params.require(:publication).permit(
          :title, :summary, :body, :sources, :category_id, :cover, :cover_alt, :upload, :featured, author_ids: []
        ))
        if params[:intent] == "preview"
          preview
          raise ActiveRecord::Rollback
        end

        case params[:intent]
        when "draft" then @publication.published_at = nil
        when "publish" then @publication.published_at = Time.current
        when "schedule"
          @publication.published_at = params[:schedule]
          unless @publication.published_at&.future?
            @publication.errors.add(:base, "Choisissez une date et une heure à venir (UTC).")
          end
        end

        if @publication.errors.empty? && @publication.save
          redirect_to edit_admin_publication_path(@publication), notice: "Article enregistré · #{@publication.status}", status: :see_other
        else
          @publication.restore_published_at!
          if params.dig(:publication, :upload).present?
            @publication.restore_cover!
            @publication.reload_image if @publication.persisted?
            @publication.errors.add(:base, "Sélectionnez à nouveau le fichier de couverture avant de réessayer.")
          end
          render :editor, status: :unprocessable_entity
          raise ActiveRecord::Rollback
        end
      end
    end
  end
end
