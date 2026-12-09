module Api
  module V1
    class SyncController < ActionController::API
      before_action :authenticate_api_token!

      def import
        batch = SyncBundleImporter.from_json!(request.body.read, user: @api_user, source: "api_sync")
        render json: batch.receipt_json.merge(status: "ok"), status: :created
      rescue SyncBundleImporter::InvalidBundle => e
        status = e.receipt.status == "invalid_json" ? :bad_request : :unprocessable_entity
        render json: e.receipt.receipt_json.merge(error: e.message), status: status
      end

      def export_reviews
        export = TeacherReviewExport.new(review_type: params[:review_type], only_unexported: params[:only_unexported] == "true")
        render json: export.as_json(exported_by: @api_user, mapping_key: :sealed_mapping)
      end

      private

      def authenticate_api_token!
        header = request.headers["Authorization"].to_s
        raw_token = header.start_with?("Bearer ") ? header.delete_prefix("Bearer ").strip : params[:token].to_s
        token = ApiToken.authenticate(raw_token)
        if token
          @api_user = token.user
        else
          render json: { error: "Unauthorized: valid Admin Bearer token required" }, status: :unauthorized
        end
      end
    end
  end
end
