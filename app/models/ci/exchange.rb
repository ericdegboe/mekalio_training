class Ci::Exchange < ApplicationRecord
  belongs_to :attempt, class_name: "Ci::Attempt", inverse_of: :exchanges

  def speech
    return unless delivered_text.present?
    { position: position || 0, text: delivered_text, source: status == "accepted" ? "meka" : "fallback" }
  end
end
