# frozen_string_literal: true

class Ci::AppContract
  # Target age of the curriculum, independent of the child's profile.
  AGES = { "CI" => 6, "CP2" => 7, "CE1" => 8, "CE2" => 9, "CM1" => 10, "CM2" => 11 }.freeze

  def self.v12(fields, niveau: "CI")
    fields.merge(v: "1.2", niveau: niveau, age: AGES.fetch(niveau))
  end
end
