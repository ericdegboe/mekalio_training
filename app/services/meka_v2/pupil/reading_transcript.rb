module MekaV2
  module Pupil
    class ReadingTranscript
      MARKS = {
        "framed-word" => "encadré", "underlined-word" => "souligné",
        "underlined-letter" => "souligné", "weight-bold" => "gras", "weight-regular" => "normal"
      }.freeze

      def initialize(task)
        @task = task
        @renderer = ApplicationController.helpers
        @parameters = @renderer.reading_parameters(task.exercise)
      end

      def support(text)
        options = @renderer.reading_case_options(@task.fields)
        return text unless options.any? || @renderer.reading_typography?(@parameters)

        project(@renderer.reading_text(text, @parameters, options: options))
      end

      def option(label, field, index)
        project(@renderer.reading_option(label, field, index + 1, @parameters))
      end

      private

      # Project the same marks as the pupil view while retaining only text.
      def project(rendered)
        return rendered unless rendered.html_safe?

        Nokogiri::HTML.fragment(rendered).children.map { |node| annotate(node) }.join
      end

      def annotate(node)
        return node.text if node.text?
        return "\n" if node.name == "br"

        classes = node["class"].to_s.split
        return "[coupure]" if classes.include?("split-mark")

        separator = classes.include?("reading-cases") ? " · " : ""
        text = node.children.map { |child| annotate(child) }.join(separator)
        classes.reduce(text) do |value, css_class|
          mark = MARKS[css_class]
          mark ? "[#{mark}: #{value}]" : value
        end
      end
    end
  end
end
