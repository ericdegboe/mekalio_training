# frozen_string_literal: true

module MekaV2
  module Pupil
    # Match only the properties on the child's current card. We never use
    # artwork from a different seed, or a whole-page capture from a reader.
    class ReasoningPicture
      OBJECTS = %w[cahier crayon chat perle mangue bol bloc sac panier chapeau].freeze
      PARCELS = {
        "sac-bleu" => "sac-ferme", "sac-rouge" => "sac-rouge-sans-poche",
        "panier-jaune" => "panier-ferme-jaune", "seau-bleu" => "seau-bleu-couvercle",
        "carton-jaune" => :yellow_carton, "coffre-jaune" => :yellow_chest
      }.freeze
      SCENES = {
        "de-gros-nuages-gris" => "ciel-gris", "un-oiseau-traverse-le-ciel" => "oiseau-passe",
        "on-installe-les-tambours" => "installe-tambours", "le-vent-plie-les-arbres" => "vent-souffle",
        "une-flaque" => "sol-mouille", "volets-fermes" => "fenetre-fermee",
        "volets-ouverts" => "fenetre-ouverte", "la-tige-est-verticale" => "tige-verticale",
        "la-tige-est-penchee" => "tige-penchee"
      }.freeze

      def initialize(page)
        @page = page
        @library = SatinLibrary.open
      end

      def complete_rows?
        return false unless %w[clarify order].include?(@page.template)

        @page.table.rows.all? { |row| items(row).one? && row.exclude?("Épais") && row.exclude?("Mince") }
      end

      # Only replace the text grid when every position has its own image
      # or an explicit gap. Keep the original cell indices for saved marks.
      def sequences
        return unless @page.template == "repair"

        rows = @page.table.rows.map { |row| items(row) }
        rows if rows.all?(&:present?)
      end

      def items(row)
        case @page.template
        when "legend" then copies(@page.scene.split.last, row[1])
        when "growth" then copies(row[1], row[2])
        when "repair"
          sequence = row.drop(1).map { |word| word == "Vide" ? :blank : item(word) }
          sequence.all? ? sequence : []
        when "origin" then parcel(row)
        when "order" then [item(row[1])].compact
        when "route" then [item(row[1])].compact
        when "sorting", "split" then [asset(row[1..3].join(" ").parameterize)].compact
        when "misplaced" then [asset(row.take(2).join(" ").parameterize)].compact
        when "change", "predict" then row.drop(1).filter_map { |word| asset(SCENES.fetch(word.parameterize, word.parameterize)) }.first(1)
        else [composite(row.drop(1))].compact
        end
      end

      def scale(row)
        return unless %w[order clarify].include?(@page.template)

        case row.drop(2).find { |value| %w[Court Courte Mince Basse Petit Petite Moyen Moyenne].include?(value) }
        when "Court", "Courte", "Mince", "Basse", "Petit", "Petite" then "small"
        when "Moyen", "Moyenne" then "medium"
        else "large"
        end
      end

      private

      def asset(key)
        entry = @library.asset(key)
        key if entry && @library.file(entry).file?
      end

      def item(word)
        key = word.to_s.parameterize.sub(/\A(une?|le|la|les)-/, "")
        return asset("perle-dore-ronde") if key == "perle-doree"

        asset(key) || asset(key.delete_suffix("s"))
      end

      def copies(label, count)
        return [] unless count.to_s.match?(/\A\d+\z/)

        Array.new(count.to_i, item(label) || :dot)
      end

      def parcel(row)
        return [] unless row.first == "Dessin"

        object, colour = @page.task.support.values_at("object", "colour")
        name = "#{object}-#{colour}"
        [asset(name) || PARCELS.fetch(name) { colour.to_sym }]
      end

      def composite(parts)
        subject, *traits = parts.map(&:parameterize)
        return unless OBJECTS.include?(subject)

        traits.map! { |t| t.sub(/-(?:un|une)-/, "-").sub(/\A(?:des|du|poil|yeux)-/, "") }
        traits.map! { |t| %w[bleue dorée doree].include?(t) ? t.delete_suffix("e") : t } if subject == "perle"
        suffix = { "cahier" => "-avec-etiquette", "panier" => "-sans-ruban",
          "sac" => "-sans-poignee", "bloc" => "-uni" }.fetch(subject, "")
        [traits, traits.reverse].each do |labels|
          key = [subject, *labels].join("-")
          match = asset(key) || asset(key + suffix)
          return match if match
        end
        nil
      end
    end
  end
end
