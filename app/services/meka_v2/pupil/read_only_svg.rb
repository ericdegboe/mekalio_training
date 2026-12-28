module MekaV2
  module Pupil
    module ReadOnlySvg
      ELEMENTS = %w[svg g path line rect circle ellipse polygon polyline text tspan defs use image
        linearGradient radialGradient stop clipPath mask pattern symbol].freeze
      ATTRIBUTES = %w[id viewBox x y width height x1 x2 y1 y2 cx cy r rx ry d points transform rotate
        preserveAspectRatio dominant-baseline dx dy font-family font-size font-weight text-anchor
        fill stroke stroke-width stroke-dasharray stroke-dashoffset stroke-linejoin stroke-linecap paint-order
        fill-rule clip-rule stroke-opacity fill-opacity opacity offset stop-color stop-opacity
        gradientTransform gradientUnits patternUnits patternTransform clip-path mask href style].freeze
      LOCAL_REFERENCE = /\A#[\w.-]+\z/
      PNG = %r{\Adata:image/png;base64,[A-Za-z0-9+/=]+\z}

      module_function

      def document(source)
        Nokogiri::XML(source) { |config| config.strict.nonet }
      end

      def clean(svg)
        return unless svg&.name == "svg"

        svg.traverse do |node|
          next if node.text?
          if !node.element? || !ELEMENTS.include?(node.name)
            node.remove
            next
          end

          node.attribute_nodes.each do |attribute|
            name = attribute.name
            value = attribute.value
            local_urls = !value.include?("url(") || value.scan(/url\(([^)]*)\)/).all? { |url| LOCAL_REFERENCE.match?(url.first) }
            keep = ATTRIBUTES.include?(name) && local_urls
            keep &&= LOCAL_REFERENCE.match?(value) || (node.name == "image" && PNG.match?(value)) if name == "href"
            attribute.remove unless keep
          end
        end
        svg
      end

      def image(svg, compact: false)
        node = clean(svg)
        return unless node && node["viewBox"].present?

        xml = node.to_xml
        if compact && xml.include?("data:image/png;base64,")
          # PNGs are already Base64. Escape the SVG markup once, leaving
          # the PNG alphabet intact, including '+' and '/' in data URLs.
          return "data:image/svg+xml,#{URI::RFC2396_PARSER.escape(xml, %r{[^A-Za-z0-9_.~:/+=-]})}"
        end
        "data:image/svg+xml;base64,#{Base64.strict_encode64(xml)}"
      end
    end
  end
end
