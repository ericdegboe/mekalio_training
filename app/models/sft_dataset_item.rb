class SftDatasetItem < ApplicationRecord
  # v0 used A for both chat shapes. Keep the original export and distinguish them on read.
  HISTORY_FORMAT = <<~SQL.squish.freeze
    CASE WHEN sft_dataset_items.format = 'A' AND sft_dataset_items.turn_count = 1
      AND sft_dataset_items.item_kind = 'voice' AND sft_conversations.mode = 'chat'
      AND (COALESCE(sft_dataset_items.message_override, sft_conversations.messages) -> 1 ->> 'content')
        NOT LIKE '%Historique des échanges précédents%'
      THEN 'single_turn' ELSE sft_dataset_items.format END
  SQL

  scope :with_history_format, -> { joins(:conversation).select("sft_dataset_items.*", "#{HISTORY_FORMAT} AS history_format") }

  belongs_to :dataset, class_name: "SftDataset", inverse_of: :items
  belongs_to :conversation, class_name: "SftConversation", inverse_of: :items
  validates :code, :format, :trajectory, presence: true
  validates :content_sha256, format: { with: /\A[a-f0-9]{64}\z/ }
  validates :split, inclusion: { in: %w[train validation] }
  validates :item_kind, inclusion: { in: %w[voice decision] }
  # Share the source dialogue or decision. Only a distinct rendering needs its own text.
  def messages=(value)
    @rendered_messages = value.as_json
  end

  def messages
    @rendered_messages || message_override || source_messages
  end

  before_validation do
    self.message_override = @rendered_messages == source_messages ? nil : @rendered_messages if @rendered_messages
  end

  validate do
    errors.add(:dataset, "est figé") if SftDataset.where(id: dataset_id, status: "frozen").exists?
    errors.add(:conversation, "doit avoir été admise") unless conversation&.status == "admitted"
    if format == "single_turn" && (item_kind != "voice" || turn_count != 1 ||
        (conversation&.mode == "chat" && messages.is_a?(Array) && messages[1].is_a?(Hash) &&
          messages[1]["content"].to_s.include?("Historique des échanges précédents")))
      errors.add(:format, "exige un seul tour sans historique")
    end
    if !messages.is_a?(Array) || messages.size < 3 || messages.size != 1 + 2 * turn_count.to_i ||
        messages.each_with_index.any? { |m, i| !m.is_a?(Hash) || m["role"] != (i.zero? ? "system" : i.odd? ? "user" : "assistant") || m["content"].blank? }
      errors.add(:messages, "ne correspondent pas aux tours annoncés")
    end
  end

  def readonly? = persisted?

  private

  def source_messages
    return conversation&.messages if item_kind == "voice"

    Array(conversation&.trace&.dig("decisions")).find { |entry| entry["decision_id"] == code }&.fetch("messages")
  end
end
