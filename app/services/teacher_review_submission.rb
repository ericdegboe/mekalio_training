class TeacherReviewSubmission
  class Invalid < StandardError; end

  FLAGS = {
    "inversion_spatiale" => "Inversion spatiale", "incoherence_outil_parole" => "Incohérence outil/parole",
    "hallucination_geste" => "Hallucination geste", "fuite_reponse" => "Fuite réponse",
    "francais_casse" => "Français cassé", "faux_mode_toucher" => "Faux mode toucher"
  }.freeze

  def initialize(review, content, params)
    @review = review
    @content = content
    @params = params
  end

  def save!(item)
    @review.reviewed_content ||= @content
    if (duration = Integer(@params[:duration_seconds], exception: false)) && duration >= 0
      elapsed = @review.spontaneous_locked? ? @review.duration_seconds.to_i : 0
      @review.duration_seconds = [ elapsed + duration, 2_147_483_647 ].min
    end
    case item
    when CurriculumUnitVersion
      alignment = choice(:alignment, TeacherReview::UNIT_ALIGNMENT_LABELS.keys)
      comment = text(:comment)
      if alignment == "needs_revision" && comment.blank?
        raise Invalid, "Précise le passage à corriger et la modification proposée."
      end
      @review.review_type = "unit_review"
      @review.payload = { "alignment" => alignment, "comment" => comment }
    when Exercise
      @review.exercise = item
      @review.review_type = "exercise_review"
      @review.payload = {
        "clarity" => score(:clarity), "drawing" => (@params[:drawing] == "non_observable" ? "non_observable" : score(:drawing)),
        "difficulty" => choice(:difficulty, %w[trop_facile juste trop_difficile]),
        "verdict" => choice(:verdict, %w[valide a_corriger a_remplacer]), "comment" => text(:comment)
      }
    when TrainingExample
      @review.exercise = item.exercise
      @review.review_type = "spontaneous_help"
      @review.training_example = item
      if @params[:step] == "lock_spontaneous"
        raise Invalid, "Ta formulation initiale est déjà verrouillée." if @review.spontaneous_locked?
        raise Invalid, "Écris d’abord ta propre formulation." if text(:spontaneous_message).empty?
        tools = @content.fetch("example").fetch("available_tools")
        @review.payload = {
          "spontaneous_tool" => choice(:spontaneous_tool, tools + [ "aucun_outil" ]),
          "spontaneous_message" => text(:spontaneous_message),
          "spontaneous_next_exercise" => text(:spontaneous_next_exercise),
          "spontaneous_locked_at" => Time.current.iso8601
        }
        @review.status = "draft"
        return @review.save!
      end
      unless @params[:step] == "finalize" && @review.spontaneous_locked?
        raise Invalid, "Enregistre d’abord tes propres mots avant de comparer les aides."
      end
      decision = choice(:decision, %w[garder reformuler remplacer])
      if decision != "garder" && text(:revised_message).empty?
        raise Invalid, "Indique les mots que tu retiens pour l’enfant."
      end
      @review.payload = @review.payload.merge("decision" => decision, "revised_message" => text(:revised_message).presence,
        "comment" => text(:comment).presence)
    when BlindDuelItem
      @review.exercise = item.exercise
      @review.review_type = "blind_duel"
      @review.blind_duel_item = item
      @review.payload = { "preference" => choice(:preference, %w[A B tie none]), "blind_note" => text(:blind_note) }
      %w[a b].each do |side|
        flags = Array(@params["flags_#{side}"]).reject(&:blank?)
        raise Invalid, "Signalement inconnu." unless (flags - FLAGS.keys).empty?
        @review.payload["flags_#{side}"] = flags.uniq
        @review.payload["scores_#{side}"] = %w[geste realisable cherche].index_with { |criterion| score("score_#{side}_#{criterion}") }
      end
    end
    @review.update!(status: "submitted", submitted_at: Time.current)
  end

  private

  def score(name)
    choice(name, %w[1 2 3 4 5]).to_i
  end

  def choice(name, allowed)
    value = @params[name].to_s
    raise Invalid, "Choisis une valeur pour chacun des critères." unless allowed.include?(value)
    value
  end

  def text(name)
    @params[name].to_s.strip
  end
end
