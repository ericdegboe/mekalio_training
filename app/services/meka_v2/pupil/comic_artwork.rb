# frozen_string_literal: true

module MekaV2
  module Pupil
    # Decorate a copy of the public strip. Keep the original bubbles, tails,
    # numbers and names, including the positions used by the touch targets.
    class ComicArtwork
      OBJECTS = { "balle" => "ball", "ballon" => "football", "mangue" => "mango",
        "panier" => "basket", "livre" => "book" }.freeze
      PORTRAITS = {
        "portrait-01" => %w[Yaya Yao Idris Bako], "portrait-02" => %w[Awa Aya Ada Alima Lala],
        "portrait-03" => %w[Afi Fati Abiba Sali Kadi], "portrait-04" => %w[Ina Dado Fara Anita Fanta],
        "portrait-05" => %w[Fatou Ami], "portrait-06" => %w[Adama Ali Salif Issa],
        "portrait-07" => %w[Habib Kodjo Komi Ayo], "portrait-08" => %w[Koffi Kofi]
      }.flat_map { |asset, names| names.map { |name| [name, asset] } }.to_h.freeze

      def initialize(strip)
        @strip = strip
        @definitions = element("defs")
        @pictures = {}
      end

      def apply(frame)
        title = @strip.at_xpath("./*[@data-kind='title']")&.text
        object = OBJECTS[title.to_s.downcase.split.last]
        return unless object

        frame.element_children.each do |panel|
          names = panel.xpath("./*[@data-kind='name']")
          drawings = panel.xpath("./*[local-name()='g']")
          next unless names.size == 2 && drawings.size == 3

          decorate(panel, names, drawings, object)
        end
        @strip.prepend_child(@definitions) if @pictures.any?
      end

      private

      def decorate(panel, names, drawings, object)
        left, right, item = drawings
        panel.element_children.take_while { |child| child != left }.each(&:remove)
        left.add_previous_sibling(element("rect", width: 416, height: 340, rx: 23, fill: "#eef6fc"))
        left.add_previous_sibling(element("path", d: "M0 182 Q208 124 416 182 V274 H0Z", fill: "#fae9bf"))
        left.add_previous_sibling(picture("house", 148, 95, 120, 72, opacity: 0.75))
        [left, right].zip(names).each do |drawing, label|
          id = PORTRAITS.fetch(label.text, drawing == left ? "portrait-03" : "portrait-01")
          drawing.replace(picture(id, label["x"].to_i - 80, 119, 160, 154))
        end
        # The object moves between panels. Its centre comes from the active story.
        item.children.remove
        item.add_child(picture(object, -38, -37, 76, 74))
      end

      def picture(id, x, y, width, height, **options)
        @pictures[id] ||= begin
          png = Rails.root.join("app/assets/images/pupil", "#{id}.png").binread
          @definitions.add_child(element("image", id: "comic-#{id}", width: width, height: height,
            href: "data:image/png;base64,#{Base64.strict_encode64(png)}"))
        end
        element("use", href: "#comic-#{id}", x: x, y: y, **options)
      end

      def element(name, **attributes) = ReadingSatin.element(@strip, name, attributes)
    end
  end
end
