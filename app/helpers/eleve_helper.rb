module EleveHelper
  include ReadingDisplayHelper
  def pupil_subjects = MekaV2::Pupil::Programme::SUBJECTS
  def pupil_domain(domain) = Admin::CatalogueHelper::DOMAIN_LABELS.fetch(domain, domain.tr("_", " ").capitalize)

  def pupil_profile_name(child)
    return child.nickname if child.nickname.split.last == child.grade

    "#{child.nickname} · #{child.grade}"
  end

  def pupil_text(text)
    text.to_s.gsub(/\\frac\{([^{}]+)\}\{([^{}]+)\}/, '\1 sur \2')
      .gsub(/\\times|\\cdot/, "×").gsub(/\\div/, "÷").delete("$").gsub(/\*{1,2}|^\s*#+\s*/, "").strip
  end

  def pupil_speaker(label = "Écouter", size: 21)
    tag.button(lucide_icon("volume-2", size: size), type: "button", class: "pupil-speak",
      aria: { label: label, pressed: false }, data: { speak: true })
  end

  def pupil_gesture_groups(board)
    controls = board.fetch("moves").each_with_index.filter_map do |label, position|
      next if label.blank?

      (board.dig("controls", position) || {}).merge("label" => label, "position" => position)
    end
    controls.group_by { |control| control["group"] }.sort_by { |group, _| group ? 0 : 1 }
  end

  def spoken_group(label, automatic: false, css_class: nil, &block)
    tag.div(class: class_names("pupil-spoken", css_class), data: { speak_block: true, automatic: automatic }) do
      safe_join([pupil_speaker(label), tag.div(capture(&block), class: "pupil-spoken-copy")])
    end
  end

  def spoken_block(text, automatic: false, audible: true, display: nil)
    text = pupil_text(text)
    return if text.blank?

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
