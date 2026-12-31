require "test_helper"

class PupilAnswerUnitsTest < ActiveSupport::TestCase
  Units = MekaV2::Pupil::AnswerUnits

  test "checked units preserve the signed result on references and on all three editions" do
    codes = Units::CHECKED.keys.reject { |id| id.match?(/-V\d+\z/) }
    assert_equal 289, codes.size
    checked = 0
    codes.group_by { |id| id.split("-").first(3).join("-") }.each do |unit, items|
      folder = MekaV2::Sources.units("MATH", unit.split("-")[1]).join(unit)
      references = MekaV2::Document.compile(MekaV2::Sources.json(folder.join("v2_batch.json")))
      variants = MekaV2::Sources.json(folder.join("variants.json")).fetch("variants").index_by { |v| v.fetch("reference_id") }
      items.each do |code|
        versions = variants.fetch(code).fetch("versions")
        assert_equal 3, versions.size
        names = Units::CHECKED.fetch(code).except("versions").keys
        [references.fetch(code), *versions.pluck("exercise")].each do |payload|
          original = Meka::Exercise.digest(payload)
          edition = payload.fetch("code")
          answers = payload.dig("correction", "controls").to_h { |c| c.values_at("field", "reference") }
          fields = payload.dig("interaction", "fields").index_by { |f| f.fetch("id") }
          with_units = answers.dup
          assert_equal "juste", grade(payload, answers), edition
          names.each do |name|
            field = fields.fetch(name)
            unit = Units.display(edition, field).fetch("unit")
            assert_predicate unit, :present?, "#{edition} / #{name}"
            with_units[name] = "#{answers.fetch(name)} #{unit}"
            wrong = unit == "kg" ? "m" : "kg"
            ["#{unit} #{unit}", "#{unit}#{unit}", wrong].each do |other|
              refute_equal "juste", grade(payload, answers.merge(name => "#{answers[name]} #{other}")), "#{edition} / #{other}"
            end
            checked += 1
          end
          assert_equal "juste", grade(payload, with_units), edition
          assert_equal original, Meka::Exercise.digest(payload)
        end
      end
    end
    assert_equal 422 * 4, checked
  end

  test "the 51 additional fields keep the right scale even for nonsequential seeds" do
    symbols = { "heures" => "h", "heure" => "h", "minute" => "min", "minutes" => "min", "secondes" => "s",
      "kg" => "kg", "g" => "g", "ajout" => "g", "litres" => "L", "centilitres" => "cL",
      "metres" => "m", "kilometres" => "km", "somme" => "FCFA" }
    checked = 0
    Units::CHECKED.each do |code, data|
      next unless code.match?(/\AM-(CE2-M05-|CE1-M07-|CP2-M06-|CE1-M04-(KILO[12]|PESEE2)|CE1-M02-HALTE|CE1-M03-DOSES|CP2-M03-VERSER|CP2-M07-SOMME)/)

      data.except("versions").each_key do |name|
        field = { "id" => name, "type" => "entier" }
        [code, *data.fetch("versions", Units::STANDARD_SEEDS).map { |seed| "#{code}-V#{seed}" }].each do |edition|
          assert_equal symbols.fetch(name), Units.unit(edition, field), "#{edition} / #{name}"
          checked += 1
        end
        assert_nil Units.unit("#{code}-V999", field)
      end
    end
    assert_equal 51 * 4, checked
  end

  test "scale, angle and measured length follow the field and edition, never a guessed column" do
    field = { "id" => "moitie", "type" => "entier" }
    assert_equal "°", Units.unit("M-CM2-G03-PLI1", field)
    assert_equal "°", Units.unit("M-CM2-G03-PLI1-V2", field)
    assert_equal "mm", Units.unit("M-CM2-G03-PLI1-V1", field.merge("unit" => "mm"))
    assert_nil Units.unit("M-CM2-G03-PLI1-V999", field)
    assert_nil Units.unit("M-CM2-G03-PLI1", field.merge("id" => "autre"))
    assert_equal "6", Units.normalize("M-CM1-P01-VIRGULE2-V2", field.merge("id" => "quantite"), "6,0 m")
    assert_equal "20", Units.normalize("M-CM1-P02-VIRGULE2-V1", field.merge("id" => "tout"), "20,0")
    assert_equal "6", Units.normalize("M-CM1-P05-RUBAN2", field.merge("id" => "second"), "6.0 m")
    assert_equal "6,0", Units.normalize("M-CE1-C01-POSER1", field.merge("id" => "somme"), "6,0")
    assert_equal "8 km", Units.normalize("M-CE2-M01-RANGS1-V1", field.merge("id" => "mesure"), "8 km")
  end

  test "a correct answer shown again has a single unit without changing a different scale" do
    assert_equal "1", Units.for_retry("1 h", "h")
    assert_equal "12", Units.for_retry("12min", "min")
    assert_equal "2,50", Units.for_retry("2,50 L", "L")
    assert_equal "1 200", Units.for_retry("1 200 F CFA", "FCFA")
    assert_equal "4 kg", Units.for_retry("4 kg", "g")
    assert_nil Units.for_retry(nil, "s")
  end

  private

  def grade(payload, answer)
    MekaV2::Pupil::Grading.grade(payload, answer).fetch(:status)
  end
end
