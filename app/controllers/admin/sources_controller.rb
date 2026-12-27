module Admin
  class SourcesController < BaseController
    prepend_before_action :protect_preview

    def show
      png = MekaV2::SourcePreview.render(params.fetch(:sha256), Integer(params.fetch(:page), 10))
      return head :not_found unless png
      send_data png, type: "image/png", disposition: "inline", filename: "page-#{params[:page]}.png"
    end

    private

    def protect_preview
      response.headers["Cache-Control"] = "private, no-store"
      response.headers["X-Content-Type-Options"] = "nosniff"
      response.headers["Cross-Origin-Resource-Policy"] = "same-origin"
      response.headers["X-Robots-Tag"] = "noindex, noarchive"
      head :forbidden unless current_user&.can_access_admin_space?
    end
  end
end
