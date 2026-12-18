class Ci::Attempt < ApplicationRecord
  belongs_to :child, class_name: "Ci::Child", inverse_of: :attempts
  belongs_to :curriculum_unit_version, optional: true
  has_many :exchanges, class_name: "Ci::Exchange", inverse_of: :attempt, dependent: :destroy

  def observe!(tool, action, value, position, resume: false, silent: false)
    raise Ci::Answer::Invalid unless tool.is_a?(String)
    raise Ci::Answer::Invalid unless action.is_a?(String) && action.match?(/\A[a-z][a-z0-9_]{0,47}\z/)
    raise Ci::Answer::Invalid unless position.is_a?(Integer) && position.between?(0, 64)
    raise Ci::Answer::Invalid unless value.nil? || (value.is_a?(Integer) && value.abs <= 10_000) ||
      (value.is_a?(String) && value.bytesize <= 160)
    raise Ci::Answer::Invalid unless (position == 0) == (action == "affiche")

    # Serialize with Answer#call, including when two tabs show the same workshop.
    owner = child
    owner.with_lock do
      reload
      selected = intervention["selected"]
      raise Ci::Answer::Invalid unless selected && tool == selected["name"]
      if position < observations.length
        receipt = observations[position]
        raise Ci::Answer::Stale unless receipt["action"] == action && receipt["value"] == value
        next # The original acknowledgement may have been lost in transit.
      end
      raise Ci::Answer::Stale unless position == observations.length
      raise Ci::Answer::Stale if owner.attempts.where(subject: subject, campaign: campaign).where("id > ?", id).exists?
      if position.positive? && (plan = selected["plan"])
        raise Ci::Answer::Invalid unless action == "etape_demo" && value.is_a?(Integer) && value.between?(1, plan.fetch("steps").length)
        silent = true
      else
        raise Ci::Answer::Invalid unless position.zero? || Ci::WorkshopEvents.allowed?(subject, selected, action)
      end
      receipt = { action: action, value: value, at: Time.current.iso8601(3) }
      receipt[:resume] = true if position.positive? && resume
      receipt[:silent] = true if position.positive? && silent
      self.observations = observations + [receipt]
      if action == "reponse_reste" && !Ci::GestureContext.new(self, position).verified_step&.key?(:reponse)
        self.observations = observations.take(position)
        raise Ci::Answer::Invalid
      end
      if Ci::Harness.adaptive?(campaign) && !selected["reveal"]
        context = Ci::GestureContext.new(self, position)
        snapshot = context.facts.dup
        snapshot[:verified] = context.verified_step if position.positive? && context.verified_step
        observations.last["learning"] = snapshot if snapshot.any?
      end
      save!
    end
  end
end
