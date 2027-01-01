module EleveHelper
  include ReadingDisplayHelper
  include PupilActionHelper
  include PupilSketchHelper
  include PupilIllustrationHelper

  def pupil_subjects = MekaV2::Pupil::Programme::SUBJECTS
  def pupil_domain(domain) = Admin::CatalogueHelper::DOMAIN_LABELS.fetch(domain, domain.tr("_", " ").capitalize)
  def pupil_grade(code) = MekaV2::Pupil::Navigation::GRADE_CHOICES.fetch(code)
  def pupil_grade_options = MekaV2::Pupil::Navigation::GRADES.invert

  def pupil_notebook?
    @support&.notebook_page.present?
  end

  def pupil_unit_icon(unit)
    artwork = MekaV2::Pupil::NotebookRegistry::UNIT_ARTWORK[unit.code]
    artwork ||= "book.png" if unit.subject == "READ" && unit.channel_policy["mode"] == "decoding"
    picture = artwork ? "pupil/#{artwork}" : eleve_artwork_path(MekaV2::Pupil::Navigation::ARTWORK.fetch(unit.domain))
    pupil_spot_art(picture, 42)
  end

  def pupil_spot_art(path, size)
    image_tag path, alt: "", width: size, height: size, class: "pupil-spot-art"
  end

  def pupil_speaker_portrait(name)
    portrait = @support.notebook_page.portrait(name)
    pupil_spot_art("pupil/#{portrait}.png", 48) if portrait
  end

  def notebook_target(marks, actions, index, focus: nil, &block)
    return tag.span(capture(&block), class: "reading-focus") if focus&.marked?(index)
    return capture(&block) unless marks

    active = marks.marked?(index)
    style = class_names("reading-token material-target", "is-marked": active)
    tag.div(data: { reading_position: index }) do
      pupil_material_action(actions[index], style, pressed: active) do
        marker = tag.span(marks.number(index), class: "passage-number") if active && %i[route compare links pairs pattern].include?(marks.mode)
        safe_join([marker, capture(&block)].compact)
      end
    end
  end

  def notebook_pattern_item(sequences, table, index)
    line, column = index.divmod(table.columns.size)
    row = table.rows.fetch(line)
    return pupil_text(row.first) if column.zero?

    label = pupil_text([row.first, table.columns.fetch(column), row.fetch(column)].join(" · "))
    item = sequences.fetch(line).fetch(column - 1)
    return image_tag(pupil_illustration_path(item), alt: label) unless item == :blank

    tag.span(class: "worksheet-symbol", data: { symbol: "blank" }, role: "img", aria: { label: label })
  end

  # The child arranges copies, leaving the given order available for rereading.
  def notebook_arrangement(marks, &block)
    return if marks.selected.empty?

    grouped = marks.mode == :sort
    items = marks.selected.map { |index| tag.li(capture(index, &block)) }
    tag.public_send(grouped ? :ul : :ol, safe_join(items), class: "worksheet-trail",
      aria: { label: grouped ? "Mon groupe" : "Mon ordre" })
  end

  def pupil_underlined_text(text, group)
    return text if group.blank?

    start = text.downcase.index(group)
    return text unless start

    safe_join([text.first(start), tag.u(text[start, group.size]), text.from(start + group.size)])
  end

  def pupil_category_art(domain)
    image_tag eleve_artwork_path(MekaV2::Pupil::Navigation::ARTWORK.fetch(domain)), alt: "",
      class: "pupil-category-art", width: 92, height: 92
  end

  def pupil_category_path(unit)
    eleve_root_path(matiere: unit.subject, categorie: unit.domain, classe: unit.grade_level.code)
  end

  def pupil_exercises(progress)
    total = pluralize(progress.total, "exercice", "exercices")
    progress.study ? "#{progress.completed} / #{total}" : total
  end

  def pupil_course_action(study)
    return "Commencer les exercices" unless study
    study.phase == "mastered" ? "Revoir les exercices" : "Reprendre les exercices"
  end

  def pupil_profile_name(child)
    return child.nickname if child.nickname.split.last == child.grade

    "#{child.nickname} · #{child.grade}"
  end

  def pupil_text(text)
    text.to_s.gsub(/\\frac\{([^{}]+)\}\{([^{}]+)\}/, '\1 sur \2')
      .gsub(/\\times|\\cdot/, "×").gsub(/\\div/, "÷").delete("$").gsub(/\*{1,2}|^\s*#+\s*/, "").strip
  end

  def pupil_column_label(column, unit)
    label = pupil_text(column)
    return label if unit.blank? || label.match?(/(?<![[:alnum:]])#{Regexp.escape(unit)}(?![[:alnum:]²³])/i)

    "#{label} (#{unit})"
  end

  def pupil_table_value(value, unit)
    return pupil_text(value) unless %w[FCFA milliards millions milliers].include?(unit) && value.is_a?(Integer)

    number_with_delimiter(value, delimiter: " ")
  end

  def pupil_speaker(label = "Écouter", size: 21)
    tag.button(lucide_icon("volume-2", size: size), type: "button", class: "pupil-speak",
      aria: { label: label, pressed: false }, data: { speak: true })
  end

  def pupil_stimulus(slot, label, compact: false)
    path = stimulus_eleve_unit_path(@unit, slot: slot, tour: @study.turn_token)
    audio_control(path, label, compact: compact)
  end

  def example_stimulus(slot, label, compact: false)
    path = example_audio_eleve_unit_path(@unit, exemple: @example_number, slot: slot, ticket: @example_ticket)
    audio_control(path, label, compact: compact)
  end

  def audio_control(path, label, compact:)
    control = tag.button(type: "button", class: class_names("pupil-speak", "pupil-audio": !compact),
      aria: { label: label, pressed: false }, title: (label if compact), data: { stimulus: path }) do
      safe_join([lucide_icon("volume-2", size: 21), (tag.span(label) unless compact)].compact)
    end
    fallback = tag.noscript do
      safe_join([tag.span(label), tag.audio(src: path, controls: true, preload: "none", aria: { label: label })])
    end
    safe_join([control, fallback])
  end

  # Use one style for the whole field, even when a new variant mixes
  # existing objects and new spatial arrangements.
  def pupil_reading_art(material, index)
    @reading_art ||= {}
    entries = @reading_art[material] ||= begin
      library = MekaV2::SatinLibrary.open
      pictures = material.fetch("tiles").map { |tile| library.reading_ci(material.fetch("bank"), tile) }
      pictures.all? ? pictures : MekaV2::Pupil::Illustrations::Reading.new.choices(material).to_a
    end
    entries[index]
  end

  def pupil_reading_fallback(material, index)
    @pupil_fallbacks ||= {}
    images = @pupil_fallbacks[material] ||= MekaV2::Pupil::ReadingFallback.images(material)
    return unless images[index]

    image_tag(images[index], alt: "", class: ("pupil-outline" if material.key?("paths")))
  end

  # A draft repeats the choices. A worked example may show only one of them.
  # Give the reader the matching source drawings, in their actual display order.
  def pupil_listening_rack(task, field, indexes, final: false, &block)
    rack = tag.div(class: "listening-rack", data: { reading_result: (true if final) }, &block)
    material = task.tiles(field)
    return rack if indexes.empty? || !material || material.dig("tiles", indexes.first, "kind") == "audio"
    return rack unless pupil_reading_art(material, indexes.first).is_a?(MekaV2::Pupil::Illustrations::Drawing::Frame)

    visible = material.merge("tiles" => material.fetch("tiles").values_at(*indexes))
    render(layout: "eleve/shared/material", locals: { material: visible }) { rack }
  end

  def pupil_gesture_groups(board)
    controls = board.fetch("moves").each_with_index.filter_map do |label, position|
      next if label.blank?

      (board.dig("controls", position) || {}).merge("label" => label, "position" => position)
    end
    if MekaV2::Pupil::ReaderBoard::INLINE_UNITS.include?(@unit.code)
      actions, history = controls.partition { |control| !control["history"] }
      controls = actions + history
    end
    controls.group_by { |control| control["group"] }.sort_by { |group, _| group ? 0 : 1 }
  end

  def spoken_group(label, automatic: false, css_class: nil, &block)
    return tag.div(capture(&block), class: css_class) if pupil_notebook?

    tag.div(class: class_names("pupil-spoken", css_class), data: { speak_block: true, automatic: automatic }) do
      safe_join([pupil_speaker(label), tag.div(capture(&block), class: "pupil-spoken-copy")])
    end
  end

  def spoken_block(text, automatic: false, audible: true, display: nil)
    text = pupil_text(text)
    return if text.blank?

    if pupil_notebook?
      return tag.p(display || text.gsub(/(?<=«) | (?=[?!:;»])/, "\u00a0"), class: "notebook-explanation")
    end
    tag.div(class: "pupil-spoken", data: { speak_block: true, automatic: automatic }) do
      safe_join([(pupil_speaker if audible), tag.p(display || text, data: { speak_text: true })].compact)
    end
  end

  def pupil_artwork(exercise)
    inventory = MekaV2::SvgLibrary.open
    return {} unless inventory

    library = MekaV2::SatinLibrary.open
    inventory.asset_ids_for(exercise.code).filter_map do |id|
      artwork = library.exercise_artwork(id)
      next unless artwork
      preview = artwork[:preview]
      [id, { preview: (eleve_artwork_path(preview.fetch("id")) if preview),
        placements: pupil_artwork_urls(artwork.fetch(:placements)) }]
    end.to_h
  end

  def pupil_material(material)
    direction = MekaV2::Pupil::ArtDirection
    if material["subject"] == "CT" && material["courseUnit"]
      illustrations = direction.course(material["courseUnit"]).transform_values do |placements|
        { placements: pupil_artwork_urls(placements) }
      end
      return material.merge("satin" => illustrations)
    end
    return material unless material["subject"] == "MATH"

    placements = pupil_artwork_urls(direction.available(direction.native_math(material)))
    material.merge("satin" => material.fetch("satin", {}).merge("math-objects" => { placements: placements }))
  end

  private

  def pupil_artwork_urls(placements)
    placements.map do |plan|
      url = plan["course_image"] ? asset_path(plan.fetch("course_image")) : eleve_artwork_path(plan.fetch("asset"))
      plan.except("asset", "course_image").merge("url" => url)
    end
  end
end
