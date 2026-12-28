module Eleve
  class BaseController < ApplicationController
    layout "eleve"
    before_action :require_family
    after_action :private_page
    helper_method :family, :profile, :pupil_theme

    private

    def family
      @family ||= Pupil::Family.find_by(id: session[:pupil_family_id]) if session[:pupil_family_id]
    end

    def profile
      @profile ||= family&.profiles&.find_by(id: session[:pupil_profile_id]) if session[:pupil_profile_id]
    end

    def require_family
      redirect_to eleve_login_path unless family
    end

    def require_profile
      redirect_to eleve_root_path unless profile
    end

    def pupil_theme = session[:pupil_theme] == "dark" ? "dark" : "light"

    def private_page
      response.headers["Cache-Control"] = "private, no-store"
    end
  end
end
