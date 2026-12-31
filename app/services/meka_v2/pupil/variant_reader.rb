# frozen_string_literal: true

module MekaV2
  module Pupil
    # These are the two public addressing schemes of the sealed readers.
    # /tasks/n/2 still displays the reference. A maths variant is always
    # /variants/n/1..3. In CM1 each edition also has a different DOM id.
    module VariantReader
      module_function

      def binding_for(exercise, version, edition)
        unit = exercise.curriculum_unit
        payload = version.fetch("exercise")
        return unless Sources::GRADES.drop(1).include?(unit.grade_level.code)

        case unit.subject
        when "MATH"
          math(exercise, unit, payload, edition)
        when "CT"
          thinking(unit, payload, version.fetch("blind_id"))
        end
      end

      def math(exercise, unit, payload, edition)
        ref = exercise.provenance.fetch("sealed_reader_route")
        position = ref[%r{\A#{Regexp.escape(unit.code)}/tasks/([1-6])/1\z}, 1]
        return unless position && edition.between?(1, 3)

        item = catalogue(unit).dig(unit.code, position.to_i - 1)
        return unless item && item["id"] == exercise.code && item["kind"] == exercise.template_payload["family"]

        card = item.fetch("cards").fetch(edition)
        view = card.fetch("view")
        step = payload.fetch("steps").sole
        return unless view.values_at("scene", "prompt") == step.values_at("scene", "prompt")
        return unless view["fields"] == payload.dig("interaction", "fields")
        return unless view["support"] == payload.dig("source", "support")&.except("id")
        return unless card.dig("demo", "expected") == payload.dig("correction", "controls").to_h { |c| c.values_at("field", "reference") }

        id = unit.grade_level.code == "CM1" ? card.fetch("id") : exercise.code
        { "sealed_reader_route" => "#{unit.code}/variants/#{position}/#{edition}", "reader_card_id" => id }
      end

      def thinking(unit, payload, blind_id)
        entry = catalogue(unit)[blind_id]
        return unless entry && entry["grade"] == unit.grade_level.code

        card = entry.fetch("task")
        return unless card.values_at("situation", "instruction") == payload.fetch("steps").sole.values_at("scene", "prompt")
        return unless card["fields"] == payload.dig("interaction", "fields")
        return unless card["support"] == payload.dig("source", "support").slice("title", "columns", "rows")

        { "sealed_reader_route" => blind_id }
      end

      def catalogue(unit)
        # Read the signed data block as JSON. Never evaluate the reader's
        # scripts here, or send any of its keys or internal controls to Rails views.
        grade = unit.grade_level.code
        ct = unit.subject == "CT"
        folder = Sources.catalogue(unit.subject, grade)
        @catalogues ||= {}
        @catalogues[folder] ||= begin
          html = ct ? Sources.ce2_reader("apercu.html") : Sources.read(folder.join("index.html"))
          id = ct ? "data" : "catalogue"
          data = html[%r{<script [^>]*\bid="#{id}"[^>]*>(.*?)</script>}m, 1]
          raise Sources::Unavailable, "Lecteur sans données" unless data

          parsed = JSON.parse(data)
          if ct
            parsed.fetch("cases").index_by { |row| row.fetch("code") }
          else
            parsed.fetch("units").to_h { |row| [row.dig("unit", "id"), row.fetch("cases")] }
          end
        end
      end
    end
  end
end
