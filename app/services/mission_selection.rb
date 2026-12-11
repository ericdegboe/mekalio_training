# Builds the fixed list of items that every teacher assigned to this mission will review.
class MissionSelection
  class Invalid < StandardError; end

  def self.help_datasets
    # One dataset per notion, following the same priority as the original single-notion form.
    DatasetVersion.select("DISTINCT ON (notion_id) dataset_versions.*")
      .order(Arel.sql("notion_id, CASE WHEN status = 'frozen' THEN 0 ELSE 1 END, frozen_at DESC, id DESC"))
  end

  def initialize(mission, params)
    @mission = mission
    @params = params
  end

  def save!
    Mission.transaction do
      case @mission.mission_type
      when "review_unit"
        units = selected_records(CurriculumUnitVersion.select(:id, :notion_id).includes(:notion), :unit_version_ids, :unit_version_id)
        notions = units.map(&:notion)
        raise Invalid, "Choisis une seule version par unité." unless notions.uniq.size == notions.size
        target_ids = units.map(&:id)
      when "review_exercises", "spontaneous_help"
        notions = selected_records(Notion, :notion_ids, :notion_id)
        datasets = self.class.help_datasets.where(notion_id: notions).index_by(&:notion_id) if @mission.mission_type == "spontaneous_help"
        target_ids = notions.flat_map do |notion|
          items = if @mission.mission_type == "review_exercises"
            notion.exercises.student_program.reorder(:code, :id).limit(12).pluck(:id)
          else
            datasets[notion.id]&.training_examples&.train_split&.order(:id)&.limit(8)&.pluck(:id) || []
          end
          raise Invalid, "Aucune situation disponible pour #{notion.code} dans ce type de mission." if items.empty?
          items
        end
      when "blind_duel"
        duel = BlindDuel.lock.find(@params[:blind_duel_id])
        notion_ids = ids_for(:notion_ids, :notion_id)
        if notion_ids.any? && notion_ids != [duel.notion_id]
          raise Invalid, "Choisis un duel appartenant à la notion sélectionnée."
        end
        @mission.blind_duel = duel
        notions = [duel.notion]
        target_ids = duel.blind_duel_items.limit(10).pluck(:id)
      else
        raise Invalid, "Choisis un type de mission."
      end

      @mission.assign_attributes(notion: notions.first, target_item_ids: target_ids)
      @mission.code = "MIS-#{notions.first.code}-#{SecureRandom.hex(5).upcase}"
      @mission.title = default_title(notions) if @mission.title.blank?
      if @mission.blind_duel && !@mission.supports_teacher_review?
        raise Invalid, "Sélectionne un duel ouvert avec une paire A/B pour chaque situation."
      end
      @mission.additional_notions = notions.drop(1)
      @mission.save!
    end
  end

  private

  def ids_for(plural, singular)
    ids = Array(@params[plural].presence || @params[singular]).reject(&:blank?)
    raise Invalid, "La sélection contient un identifiant invalide." unless ids.all? { |id| id.to_s.match?(/\A[1-9]\d*\z/) }
    ids.map(&:to_i).uniq
  end

  def selected_records(scope, plural, singular)
    ids = ids_for(plural, singular)
    raise Invalid, "Sélectionne au moins une unité ou une notion." if ids.empty?
    records = scope.where(id: ids).index_by(&:id)
    raise Invalid, "Une des sélections est introuvable. Vérifie les unités et les notions choisies." unless records.size == ids.size
    ids.map { |id| records.fetch(id) }
  end

  def default_title(notions)
    action = { "review_unit" => "Relecture", "review_exercises" => "Relecture des exercices",
               "spontaneous_help" => "Aide à un enfant", "blind_duel" => "Comparaison de deux coachs" }.fetch(@mission.mission_type)
    codes = notions.first(3).map(&:code).join(", ")
    codes += " et #{notions.size - 3} autres" if notions.size > 3
    "#{action} · #{codes}"
  end
end
