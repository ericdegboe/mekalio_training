module Admin
  class PublicationCreditsController < BaseController
    before_action :require_admin_write!
    before_action :load_collection

    def index
    end

    def create
      save_entry(@entries.new)
    end

    def update
      save_entry(@entries.find(params[:id]))
    end

    def destroy
      entry = @entries.find(params[:id])
      if entry.publications.exists?
        redirect_to @list, alert: "Cette entrée est utilisée par un article.", status: :see_other
      else
        entry.destroy!
        redirect_to @list, notice: "Entrée supprimée.", status: :see_other
      end
    end

    private

    def load_collection
      @authors = params[:kind] == "auteurs"
      @entries = (@authors ? PublicationAuthor : PublicationCategory).order(:id)
      @list = admin_publication_credits_path(kind: params[:kind])
    end

    def save_entry(entry)
      if entry.update(name: params[:name])
        redirect_to @list, notice: "Modification enregistrée.", status: :see_other
      else
        redirect_to @list, alert: "Le nom doit être renseigné, unique et respecter la longueur maximale.", status: :see_other
      end
    end
  end
end
