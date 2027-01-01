# frozen_string_literal: true

module PupilIllustrationHelper
  def pupil_illustration_path(key)
    return eleve_artwork_path(key) unless key.is_a?(Symbol)

    asset_path(MekaV2::Pupil::Illustrations::Drawing.local_path(key))
  end

  # External assets are reused across panels and frames. Only geometry from
  # the renderer is included in the SVG, never free text or raw catalogue HTML.
  def pupil_illustration(frame, css: "satin-picture")
    tag.svg viewBox: "0 0 #{frame.width} #{frame.height}", class: css, aria: { hidden: true } do
      safe_join(frame.layers.map do |layer|
        x, y, width, height = layer.box
        opened = layer.effect == :open
        tag.image(href: pupil_illustration_path(layer.key), x: x, y: y, width: width, height: height,
          preserveAspectRatio: opened ? "none" : "xMidYMid meet",
          transform: ("translate(#{2 * x + width} 0) scale(-1 1)" if opened), data: { effect: layer.effect })
      end)
    end
  end
end
