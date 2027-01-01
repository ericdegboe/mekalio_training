# frozen_string_literal: true

# One transport for all marks, tools and support changes. The child submits
# a turn token while the local workshop replays its signed trace.
module PupilActionHelper
  def pupil_position_form(style, &block)
    form_with url: gesture_destination, method: :post, class: style, data: { adaptive_action: true } do
      state = gesture_state.map { |key, value| hidden_field_tag(key, value, id: nil) }
      safe_join(state << capture(&block))
    end
  end

  def pupil_material_action(action, css, pressed: nil, &block)
    return tag.div(class: css, &block) unless action

    aria = { label: action.fetch("description"), pressed: pressed }.compact
    gesture_button(action, class: css, aria: aria, &block)
  end

  def pupil_support_switch(action)
    return unless action

    pupil_material_action(action, "message-switch") do
      safe_join([lucide_icon("arrow-left-right", size: 17), action.fetch("description")])
    end
  end

  def pupil_message_target(actions, position, marked, row, &block)
    return tag.span(class: "message-target", &block) if actions.empty?

    action = actions.fetch(marked ? 0 : position)
    gesture_button(action, class: "message-target", data: { message_position: position },
      aria: { pressed: marked, label: row.join(". "), description: action.fetch("description") }, &block)
  end

  private

  def gesture_destination = @lab_path || gesture_eleve_unit_path(@unit)
  def gesture_state = @lab_path ? { trace: @lab_trace } : { turn: @study.turn_token }

  def gesture_button(action, **attributes, &block)
    button_to gesture_destination, **attributes, params: gesture_state.merge(support_action: action.fetch("ref")),
      form: { data: { adaptive_action: true } }, &block
  end
end
