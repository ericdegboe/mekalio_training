# frozen_string_literal: true

module PupilSketchHelper
  def pupil_boundary_options(marks, pair, actions)
    size = marks.pair_size(pair)
    choices = (0..size).filter_map do |n|
      action = actions[marks.boundary_index(pair, n)]
      ["#{n} et #{size - n}", action["ref"], { data: { quantity: n } }] if action
    end
    options_for_select(choices)
  end

  def pupil_sample_positions(marks, row, actions)
    (0..marks.samples.fetch(row).limit).filter_map do |n|
      action = actions[marks.index(row, :move, n)]
      ["Repère #{n}", action.fetch("ref"), { data: { quantity: n } }] if action
    end
  end

  def pupil_emphasis(value, range)
    text = pupil_text(value)
    return text unless range

    safe_join([text[0...range.begin], tag.span(text[range], class: "worksheet-clue"), text[(range.end + 1)..]])
  end

  def pupil_sketch_shapes(sketch)
    safe_join(sketch.shapes.map do |shape|
      attrs = shape.attrs
      case shape.kind
      when :image
        content_tag(:image, "", attrs.merge(href: pupil_illustration_path(shape.content)))
      when :compass, :ruler, :set_square, :fold_2d
        tool = render("eleve/units/mathematics/tools/#{shape.kind}", **shape.content)
        content_tag(:g, tool, attrs.merge(class: "drawing-tool", data: { demonstration_tool: shape.kind }))
      else
        content_tag(shape.kind, shape.content, attrs)
      end
    end)
  end

  def pupil_sketch_options(sketch, actions)
    choices = sketch.targets.filter_map.with_index do |point, index|
      item = actions[index]
      [item["description"], item["ref"], { data: { x: point.x, y: point.y, label: point.label } }] if item
    end
    options_for_select(choices)
  end
end
