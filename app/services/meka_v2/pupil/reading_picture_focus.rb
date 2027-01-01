# frozen_string_literal: true

module MekaV2
  module Pupil
    # Positions are local to an edition. In particular two pictures may
    # disagree at different corners, even when their names are identical.
    class ReadingPictureFocus
      CORNERS = /en (haut|bas) (?:à|au) (gauche|milieu|droite)/i

      def initialize(example, material, fields, stage)
        @cue = example.steps.fetch(stage - 1)
        @complete = []
        @spots = case material.layout
        when :picture_print then example.positions(fields.first)
        when :comic then example.pointed_cases(stage)
        when :bowls then named_items(material.figure.fetch(:bowls).pluck(:name))
        when :model then patterns(material.figure)
        when :plan then landmarks(material.figure.fetch(:maps))
        when :diagram then nodes(material.figure.fetch(:nodes))
        end
      end

      def visible? = @spots.any? || @complete.any?
      def marked?(index) = @spots.include?(index)
      def panel(strip) = @spots[strip]
      def whole_frame?(index) = @complete.include?(index)
      def trace_arrows? = @spots.empty?

      private

      def named_items(labels)
        labels.each_index.select { |i| @cue.downcase.include?(labels.fetch(i).downcase) }
      end

      def landmarks(maps)
        return corners(@cue, 2) if maps.one?

        plans = named_items(maps.pluck(:top))
        maps.each_with_index.flat_map do |map, i|
          next [] if plans.any? && !plans.include?(i)

          cells = map.fetch(:cells)
          named_items(cells).map { |j| i * cells.size + j }
        end
      end

      def patterns(figure)
        frames = figure.fetch(:frames)
        sections = frames.many? ? @cue.split(/le dessin [[:upper:]]\b/i).drop(1) : [@cue]
        @complete = sections.each_index.select { |i| sections.fetch(i).include?("respecte bien") }
        frames.each_with_index.flat_map do |frame, i|
          size = frame.fetch(:cells).size
          corners(sections[i].to_s, figure.fetch(:columns)).map { |position| i * size + position }
        end
      end

      def corners(text, width)
        text.downcase.scan(CORNERS).map do |row, side|
          offset = row == "haut" ? 0 : width
          offset + { "gauche" => 0, "milieu" => 1, "droite" => width - 1 }.fetch(side)
        end
      end

      def nodes(items)
        letters = @cue.scan(/(?:case|repère|vers) ([A-Z])\b/).flatten
        if letters.any?
          items.each_index.select { |i| letters.include?(items.fetch(i).fetch(:title).split.last) }
        else
          items.each_index.select { |i| @cue.include?(items.fetch(i).values_at(:title, :label).join(" · ")) }
        end
      end
    end
  end
end
