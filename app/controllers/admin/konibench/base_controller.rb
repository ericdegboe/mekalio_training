module Admin
  module Konibench
    class BaseController < Admin::BaseController
      prepend_before_action :no_store
      before_action :require_konibench_admin!

      private

      def require_konibench_admin!
        return head :forbidden unless current_user.admin?
        head :not_acceptable unless request.format.html?
      end
    end
  end
end
