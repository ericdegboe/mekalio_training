# Only a schedule for the local pilot. Answers, gestures and outcomes
# still come through the ordinary child interface. Last item = transfer.
class Ci::PilotV2 < Ci::DialogueReplay
  CAMPAIGN = "memoire-ci-v2"
  MODE = 5
  ORDERS = [[1,2,3,4], [3,1,2,4], [2,3,1,4], [1,3,2,4], [2,1,3,4]].freeze
  CARDS = {
    "maths" => [
      %w[M08.1-PRAC-1 M15.1-PRAC-1 M15.2-PRAC-2 M16.1-ASMT-1 M16.1-PRAC-2],
      %w[M15.1-PRAC-1 M15.1-PRAC-2 M16.1-IND-1 M16.1-PRAC-1 M16.1-IND-2],
      %w[M15.1-PRAC-2 M15.2-PRAC-1 M14.1-PRAC-1 M15.1-PRAC-1 M15.1-IND-1],
      %w[M15.4-PRAC-1 M15.3-PRAC-1 M16.3-PRAC-1 M15.2-PRAC-1 M15.2-IND-1],
      %w[M09.1-PRAC-1 M08.2-PRAC-1 M15.1-IND-2 M15.3-PRAC-2 M15.3-IND-1]
    ],
    "lecture" => [
      %w[L01.1-PRAC-1 L12.3-PRAC-1 L12.2-PRAC-1 L12.2-PRAC-2 L12.2-IND-2],
      %w[L01.1-IND-1 L12.3-PRAC-2 L12.1-PRAC-1 L12.2-PRAC-1 L12.2-IND-1],
      %w[L01.1-PRAC-2 L12.2-PRAC-2 L12.1-PRAC-2 L12.3-PRAC-1 L12.3-IND-1],
      %w[L04.1-PRAC-1 L12.3-PRAC-2 L01.1-PRAC-2 L01.1-PRAC-1 L01.1-IND-1],
      %w[L04.1-PRAC-2 L12.1-IND-1 L12.2-IND-2 L12.1-PRAC-1 L12.1-IND-2]
    ],
    "pensee" => [
      %w[PC01.1-PRAC-1 PC01.1-IND-1 PC01.2-IND-1 PC03.2-IND-1 PC03.2-PRAC-1],
      %w[PC01.1-PRAC-2 PC02.1-PRAC-1 PC03.2-PRAC-1 PC01.2-PRAC-1 PC01.2-IND-1],
      %w[PC01.1-PRAC-1 PC01.2-PRAC-1 PC02.1-PRAC-2 PC03.2-PRAC-1 PC03.2-IND-1],
      %w[PC01.1-PRAC-2 PC01.2-IND-1 PC02.1-IND-1 PC01.1-PRAC-1 PC01.1-IND-1],
      %w[PC01.2-PRAC-1 PC01.1-IND-1 PC02.2-PRAC-1 PC03.2-RET-1 PC03.2-ASMT-1]
    ]
  }.freeze

  def profile_slot
    child.family.children.order(:id).ids.index(child.id) % ORDERS.size
  end

  def self.plan(subject, slot)
    index = Ci::Catalog.units(subject).flat_map do |unit|
      unit[:skills].flat_map do |skill|
        skill[:items].map { |item| [item[:code], { unit: unit, skill: skill, item: item }] }
      end
    end.to_h
    CARDS.fetch(subject).fetch(slot).each_with_index.map do |code, i|
      index.fetch(code).merge(target_errors: ORDERS.fetch(slot)[i], transfer: i == 4)
    end
  end

  def payload
    super.tap { |data| data[:label] = "À toi de jouer · #{current.dig(:item, :code)}" if current&.dig(:transfer) }
  end
end
