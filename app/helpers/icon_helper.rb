module IconHelper
  LUCIDE_ICONS = JSON.parse(Rails.root.join("vendor/lucide/icons.json").read).fetch("icons").freeze

  def lucide_icon(name, size: 18)
    paths = LUCIDE_ICONS.fetch(name).map { |element, attributes| tag.public_send(element, **attributes) }
    tag.svg(safe_join(paths), viewBox: "0 0 24 24", width: size, height: size, fill: "none",
      stroke: "currentColor", "stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round",
      "aria-hidden": true, class: "lucide-icon")
  end
end
