module Admin
  class SyncController < BaseController
    before_action :require_admin_write!, only: %i[upload rotate_token]

    def index
      @batches = ImportBatch.includes(:user).recent.limit(20)
      @tokens = current_user.admin? ? current_user.api_tokens.order(created_at: :desc) : ApiToken.none
      @new_raw_token = flash[:raw_api_token]
    end

    def upload
      raw_json = if params[:bundle_file].present?
                   params[:bundle_file].read
                 else
                   params[:bundle_json].to_s
                 end
      if raw_json.blank?
        return redirect_to admin_sync_path, alert: "Fournis un fichier JSON ou colle un bundle JSON valide."
      end

      batch = SyncBundleImporter.from_json!(raw_json, user: current_user, source: "web_upload")
      redirect_to admin_sync_path(anchor: "import_#{batch.id}"), notice: "Lot « #{batch.bundle_name} » enregistré."
    rescue SyncBundleImporter::InvalidBundle => e
      redirect_to admin_sync_path(anchor: "import_#{e.receipt.id}"), alert: "Lot refusé. #{e.message}"
    end

    def rotate_token
      current_user.api_tokens.active.update_all(active: false)
      _record, raw = ApiToken.issue_for!(user: current_user, name: params[:token_name].presence || "CLI Sync Local")
      flash[:raw_api_token] = raw
      redirect_to admin_sync_path, notice: "Nouveau jeton API généré (copie-le maintenant, il ne sera plus affiché en clair)."
    end
  end
end
