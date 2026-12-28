module Eleve
  class HomeController < BaseController
    skip_before_action :require_family, only: :theme
    before_action :require_profile, only: :change_grade

    def show
      @navigation = MekaV2::Pupil::Navigation.new(profile, params, active_grade: session[:pupil_active_grade]) if profile
      if @navigation&.category
        @units = @navigation.units
      elsif @navigation&.subject
        @categories = @navigation.categories
      else
        @profiles = ordered_profiles
        @demo_profiles = demo_profiles?
        return unless profile

        @resume = @navigation.resume
        @subjects = @navigation.subjects
      end
    end

    def select
      open_profile(family.profiles.find(params[:id]))
      redirect_to eleve_root_path, status: :see_other
    end

    def change_grade
      grade = params[:classe]
      return head :bad_request unless MekaV2::Pupil::Navigation::GRADE_CHOICES.include?(grade)

      if grade != "tout" && demo_profiles?
        open_profile(ordered_profiles.find { |child| child.grade == grade })
      elsif grade == profile.grade
        session.delete(:pupil_active_grade)
      else
        session[:pupil_active_grade] = grade
      end
      redirect_to eleve_root_path, status: :see_other
    end

    def theme
      session[:pupil_theme] = params[:theme] == "dark" ? "dark" : "light"
      redirect_back_or_to eleve_root_path, allow_other_host: false, status: :see_other
    end

    private

    def ordered_profiles
      @ordered_profiles ||= family.profiles.in_order_of(:grade, MekaV2::Pupil::Navigation::GRADES.keys)
        .order(:nickname, :id).to_a
    end

    # Only the complete set created by seed_eleve_demo has one profile per class.
    # On a family account, choosing a class must never switch children.
    def demo_profiles?
      ordered_profiles.map(&:grade) == MekaV2::Pupil::Navigation::GRADES.keys &&
        ordered_profiles.all? { |child| child.nickname == "Démo #{child.grade}" }
    end

    def open_profile(child)
      session[:pupil_profile_id] = child.id
      session.delete(:pupil_active_grade)
      session.delete(:pupil_parent_at)
    end
  end
end
