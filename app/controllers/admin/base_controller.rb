module Admin
  class BaseController < ApplicationController
    before_action :require_admin_space!
    layout "admin"
    helper_method :admin_grades

    private

    def admin_grades
      @admin_grades ||= GradeLevel.order(:position).to_a
    end
  end
end
