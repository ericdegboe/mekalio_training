# Practice and assessment share grade locks. The short, separately authored
# checks still control promotion; practicing a catalogue card never unlocks a grade.
class Ci::PrimaryProgramme
  GRADES = {
    "CI" => ["CI", "5 à 6 ans"], "CP2" => ["CP", "6 à 8 ans"],
    "CE1" => ["CE1", "7 à 9 ans"], "CE2" => ["CE2", "8 à 10 ans"],
    "CM1" => ["CM1", "9 à 11 ans"], "CM2" => ["CM2", "10 à 12 ans"]
  }.freeze
  SUBJECTS = { "MATH" => "maths", "READ" => "lecture", "CT" => "pensee" }.freeze

  def self.options
    GRADES.map { |key, (label, ages)| ["#{label} · #{ages}", key] }
  end

  def self.ci_passed?(progress)
    Ci::Catalog::SUBJECTS.keys.all? do |subject|
      skills = progress.dig(subject, "skills")
      skills && Ci::Catalog.units(subject).all? do |unit|
        unit[:skills].all? { |skill| skills.dig(skill[:code], "passed") == true }
      end
    end
  end

  def self.grades
    @grades ||= begin
      by_grade = Meka::Catalogue.nodes.values.group_by { |unit| unit.fetch("classe") }
      GRADES.map do |key, (label, ages)|
        subjects = by_grade.fetch(key).group_by { |unit| SUBJECTS.fetch(unit.fetch("matiere")) }
        lessons = subjects.transform_values do |units|
          units.sort_by { |unit| unit.fetch("id") }.map do |unit|
            unit.slice("id", "title", "institutionnalisation", "methode", "prerequis")
          end
        end
        { key: key, label: label, ages: ages, subjects: lessons }
      end.freeze
    end
  end

  def self.checks
    @checks ||= Rails.root.join("config/primary_checks.txt").each_line.to_h do |line|
      id, question, *choices = line.strip.split("|")
      raise "Invalid check #{id}" unless question.present? && choices.uniq.size == 3 && choices.size == 3 && choices.all?(&:present?)
      [id, { question: question, choices: choices }]
    end.freeze
  end

  def initialize(child)
    @child = child
  end

  def highest
    @child.progress.dig("primary", "unlocked") || (self.class.ci_passed?(@child.progress) ? "CP2" : "CI")
  end

  def passed
    @child.progress.dig("primary", "passed") || []
  end

  def catalogue
    last = GRADES.keys.index(highest)
    self.class.grades.map.with_index do |grade, i|
      next grade.except(:subjects).merge(locked: true) if i > last
      grade.merge(current: i == last)
    end
  end

  def question(id)
    check = accessible_check(id)
    { question: check[:question], choices: check[:choices].shuffle }
  end

  def answer(id, choice)
    @child.with_lock do
      check = accessible_check(id)
      raise Ci::Answer::Invalid unless check[:choices].include?(choice)
      next { correct: false } unless choice == check[:choices].first
      successes = passed | [id]
      year = self.class.grades.find { |grade| grade[:key] == highest }
      complete = year[:subjects].values.flatten.all? { |unit| successes.include?(unit["id"]) }
      following = GRADES.keys[GRADES.keys.index(highest) + 1] if complete
      state = @child.progress.fetch("primary", {}).merge("passed" => successes, "unlocked" => following || highest)
      @child.update!(progress: @child.progress.merge("primary" => state))
      { correct: true, unlocked: following }
    end
  end

  def authorize_unit!(id)
    raise ActiveRecord::RecordNotFound unless id.is_a?(String)
    allowed = GRADES.keys.take(GRADES.keys.index(highest) + 1)
    raise ActiveRecord::RecordNotFound unless allowed.include?(id.split("-").first) && Meka::Catalogue.nodes.key?(id)
  end

  private

  def accessible_check(id)
    authorize_unit!(id)
    self.class.checks.fetch(id) { raise ActiveRecord::RecordNotFound }
  end
end
