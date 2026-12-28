module Eleve
  class HomeController < BaseController
    skip_before_action :require_family, only: :theme

    def show
      @profiles = family.profiles.order(:nickname)
      return unless profile

      programme = MekaV2::Pupil::Programme
      @subject = programme::SUBJECTS.key?(params[:matiere]) ? params[:matiere] : nil
      @grade = MekaV2::Sources::GRADES.include?(params[:classe]) ? params[:classe] : profile.grade
      @notions = params[:vue] == "notion"
      return unless @subject

      scope = programme.units.where(subject: @subject)
      scope = scope.where(grade_levels: { code: @grade }) unless @notions
      @domains = scope.distinct.pluck(:domain).sort
      @notion = params[:notion] if @notions && @domains.include?(params[:notion])
      scope = scope.where(domain: @notion) if @notion
      @units = programme.ordered(scope).preload(:grade_level).to_a
      @studies = profile.studies.where(curriculum_unit_id: @units.map(&:id)).index_by(&:curriculum_unit_id)
      if @notions
        @relations = UnitRelation.where(source_unit_id: @units.map(&:id), relation_type: "prerequisite",
          target_unit_id: programme.units.select("curriculum_units.id"))
          .order(:position, :id).includes(target_unit: :grade_level).group_by(&:source_unit_id)
      end
    end

    def select
      selected = family.profiles.find(params[:id])
      session[:pupil_profile_id] = selected.id
      session.delete(:pupil_parent_at)
      redirect_to eleve_root_path, status: :see_other
    end

    def theme
      session[:pupil_theme] = params[:theme] == "dark" ? "dark" : "light"
      redirect_back_or_to eleve_root_path, allow_other_host: false, status: :see_other
    end
  end
end
