# frozen_string_literal: true

module MekaV2
  module Pupil
    # The same public parameters that draw the lesson are used to locate
    # the objects on this exercise. Coordinates never identify a solution.
    class ReadingIllustration
      attr_reader :figure, :table, :layout

      def initialize(task, layout)
        @task = task
        @layout = layout
        if layout == :data
          source = ReaderBoard.document(task.exercise)&.fetch("document") || task.support
          @table = NotebookTable.new(source)
        elsif %i[plan diagram model bowls].include?(layout)
          @figure = ReadingFigure.build(task.exercise.curriculum_unit.code, task.reading_parameters)
        end
      end

      def valid?
        case layout
        when :data then table.valid?
        when :comic then drawings.present? && strips.size == drawings.size && positions.size == strips.size * 2
        when :picture_print then @task.fields.all? { |field| ink(field)&.fetch("paths")&.all?(&:present?) }
        else figure.present?
        end
      end

      def ink(field) = @task.vector_material(field, @task.fields.index(field))
      def drawings = @drawings ||= ReaderBoard.new(@task.exercise, theme: "light").call.fetch("drawings")
      def strips = @strips ||= @task.support.fetch("text").split("\n\n")

      def description
        return table.text if table
        return ReadingFigure.transcript(figure) if figure

        ""
      end

      def positions
        case layout
        when :comic then @panels ||= comic_panels
        when :data then table.positions
        when :bowls then [figure.fetch(:bowls).pluck(:name)]
        when :diagram then [figure.fetch(:nodes).map { |node| [node[:title], node[:label]].join(" · ") }]
        when :plan then figure.fetch(:maps).map { |map| map[:cells].map { |cell| "#{map[:top]} · #{cell}" } }
        when :model then figure.fetch(:frames).map { |frame| model_positions(frame) }
        when :picture_print then @task.fields.map { |field| field["options"].map { |card| "#{field['label']} · #{card}" } }
        end
      end

      private

      # The drawing has two panels, each with a speech bubble and two
      # speakers. Only the public captions become targets, never the arrows.
      def comic_panels
        strips.flat_map.with_index(1) do |strip, number|
          caption, *lines = strip.lines(chomp: true)
          next [] unless lines.size == 4

          lines.each_slice(2).with_index(1).map do |(speech, names), panel|
            people = names.split(" · ")
            words = speech[/«.+»/]
            return [] unless people.size == 2 && words

            ["Bulle #{words}", *people].map { |item| "Planche #{number} · #{caption} · case #{panel} · #{item}" }
          end
        end
      end

      def model_positions(frame)
        frame[:cells].map.with_index(1) do |cell, i|
          "#{frame[:title]}, case #{i} · #{cell ? cell[:label] : 'case vide'}"
        end
      end
    end
  end
end
