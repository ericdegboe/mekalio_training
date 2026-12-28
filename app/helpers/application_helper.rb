module ApplicationHelper
  def curriculum_anchors(unit_code, destinations)
    files = %w[M01 N01].include?(unit_code) ? CiCurriculumImporter::M01_FILES : CiCurriculumImporter::FILES
    files.each_with_object({}) do |(section, filenames), anchors|
      Array(filenames).each { |name| anchors[name] = destinations.fetch(section) }
    end
  end

  def curriculum_code_legend(section, document, subject)
    case section
    when "exercices"
      return { "PRAC" => "Exercice d’entraînement" } if document.match?(/\b(?:CI|CP2|CE1|CE2|CM1|CM2)-(?:MATH|READ|CT)-\d{2}-PRAC-/)
      { "ENT" => "Exercice d’entraînement" } if subject == "lecture"
    when "evaluation"
      if document.match?(/\b(?:CI|CP2|CE1|CE2|CM1|CM2)-(?:MATH|READ|CT)-\d{2}-ASMT-/)
        { "ASMT" => "Bilan", "IND" => "Vérification autonome", "RET" => "Rappel différé" }
      elsif subject == "lecture"
        { "BIL-A / BIL-B" => "Bilan, forme A ou B", "VA" => "Vérification autonome", "RD" => "Rappel différé" }
      end
    end
  end

  def curriculum_document(markdown, anchors: {}, bilan_cards: {}, math_notation: false)
    renderer = CurriculumMarkdown.new(anchors)
    # Keep bold teaching cues inside legacy italic quotations readable in Redcarpet.
    source = markdown.gsub(/(?<!\*)\*«([^«»\n]+)»\*(?!\*)/) do |quotation|
      inner = Regexp.last_match(1)
      inner.include?("**") ? "«#{inner}»" : quotation
    end
    html = Redcarpet::Markdown.new(renderer, tables: true, fenced_code_blocks: true, no_intra_emphasis: true).render(source)
    safe = sanitize(html, tags: %w[p h3 h4 h5 h6 strong em ul ol li pre code a table thead tbody tr th td br blockquote], attributes: %w[href])
    fragment = Nokogiri::HTML5.fragment(safe)
    if math_notation
      fragment.xpath(".//text()").each { |node| node.content = Notion.math_display_text(node.content) }
    end
    remaining_bilan_cards = bilan_cards.dup
    fragment.css("table").each do |table|
      first_cells = table.css("tbody tr > td:first-child")
      if first_cells.any? && first_cells.all? { |cell| cell.text.strip.match?(/\A(?:CI|CP2|CE1|CE2|CM1|CM2)-(?:MATH|READ|CT)-\d{2}-(?:PRAC|ASMT|IND|RET)-/) }
        table["class"] = "curriculum-identified-table"
      end
      headings = table.css("thead th").map(&:text)
      table.css("tbody tr").each do |row|
        cells = row.css("td")
        cells.each_with_index { |cell, index| cell["data-label"] = headings.fetch(index, "") }
        reference = cells.first&.text&.strip
        if (exercise = remaining_bilan_cards.delete(reference))
          row["id"] = reference
          link = link_to("Voir la fiche", admin_exercise_path(exercise), data: { turbo_frame: "_top" },
            aria: { label: "Voir la fiche #{exercise.code}" })
          cells.first.add_child(tag.div(link))
        end
      end
    end
    fragment.css("p strong, h3, h4, h5").each do |heading|
      reference = heading.text.strip.split.first
      next unless reference&.match?(/\A(?:CP2|CE1|CE2|CM1|CM2)-(?:MATH|READ|CT)-/)
      next unless (exercise = remaining_bilan_cards.delete(reference))
      heading["id"] = reference
      heading.add_next_sibling(tag.span(" · ".html_safe + link_to("Voir la fiche", admin_exercise_path(exercise, from: "catalogue"),
        data: { turbo_frame: "_top" }, aria: { label: "Voir la fiche #{exercise.code}" })))
    end
    fragment.to_html.html_safe
  end

  def status_badge(status, label = nil)
    css = case status.to_s
          when "champion", "validated", "approved", "ACCEPTE", "PASS", "completed", "frozen", "active"
            "badge-green"
          when "in_review", "reviewed", "pilot", "in_progress", "open", "blind_duel"
            "badge-iris"
          when "revision_needed", "pending", "revised", "review_exercises", "draft"
            "badge-amber"
          when "rejected", "REJETE", "FAIL", "flagged", "failed"
            "badge-red"
          else
            "badge-muted"
          end
    content_tag(:span, label || status.to_s.humanize, class: "badge #{css}")
  end

  def catalogue_subject_name(subject)
    subject.code == "critical_thinking" ? "Pensée critique" : subject.name
  end

  def nav_link_class(active)
    active ? "nav-link is-active" : "nav-link"
  end

  def epoch_svg_chart(epoch_metrics, width: 680, height: 190)
    points = Array(epoch_metrics).select { |e| e["eval_loss"].present? || e["train_loss"].present? }
    return content_tag(:div, "Aucune courbe d’époque enregistrée.", class: "text-subtle") if points.empty?

    vals = points.flat_map { |p| [ p["eval_loss"]&.to_f, p["train_loss"]&.to_f ].compact }
    min_v = [ (vals.min - 0.08).floor(1), 0.0 ].max
    max_v = (vals.max + 0.08).ceil(1)
    max_v = min_v + 0.5 if max_v <= min_v

    # Horizontal point positions are percentages so the plot can resize without scaling text.
    min_width = [ width / 2.0, 98 + points.size * 44 ].max.ceil
    top = 26.0
    bottom = height - 28.0
    span_y = bottom - top

    map_x = ->(idx) { points.one? ? 50.0 : (100.0 * idx / (points.size - 1)) }
    map_y = ->(v) { bottom - ((v - min_v) / (max_v - min_v)) * span_y }

    eval_pts = []
    train_pts = []
    points.each_with_index do |p, idx|
      x = map_x.call(idx).round(1)
      eval_pts << [ x, map_y.call(p["eval_loss"].to_f).round(1), p ] if p["eval_loss"].present?
      train_pts << [ x, map_y.call(p["train_loss"].to_f).round(1), p ] if p["train_loss"].present?
    end

    grid_lines = (0..3).map do |i|
      v = min_v + (i.to_f / 3.0) * (max_v - min_v)
      y = map_y.call(v).round(1)
      %(<line x1="0" y1="#{y}" x2="100%" y2="#{y}" stroke="var(--border-subtle)"/>) +
        %(<text x="-12" y="#{y + 4}" fill="var(--text-subtle)" text-anchor="end">#{format('%.2f', v)}</text>)
    end.join

    x_labels = points.each_with_index.map do |p, idx|
      x = map_x.call(idx).round(1)
      %(<text x="#{x}%" y="#{height - 6}" fill="var(--text-subtle)" text-anchor="middle">Ep #{p['epoch'] || (idx + 1)}</text>)
    end.join

    eval_poly = eval_pts.size > 1 ? %(<polyline fill="none" stroke="var(--amber)" stroke-width="2.2" stroke-dasharray="5 3" stroke-linejoin="round" vector-effect="non-scaling-stroke" points="#{eval_pts.map { |x, y, _| "#{x},#{y}" }.join(' ')}"/>) : ""
    train_poly = train_pts.size > 1 ? %(<polyline fill="none" stroke="var(--accent)" stroke-width="2.2" stroke-linejoin="round" vector-effect="non-scaling-stroke" points="#{train_pts.map { |x, y, _| "#{x},#{y}" }.join(' ')}"/>) : ""

    eval_dots = eval_pts.each_with_index.map do |(x, y, p), idx|
      r = p["is_best"] ? 5.2 : 3.6
      ring = p["is_best"] ? %(<circle cx="#{x}%" cy="#{y}" r="8.5" fill="none" stroke="var(--green)" stroke-width="1.5"/>) : ""
      lbl = %(<text x="#{x}%" y="#{y - 11}" fill="#{p['is_best'] ? 'var(--green)' : 'var(--text-muted)'}" font-weight="#{p['is_best'] ? '700' : '500'}" text-anchor="#{idx == 0 ? 'start' : 'middle'}">#{format('%.3f', p['eval_loss'].to_f)}</text>)
      "#{ring}<circle cx=\"#{x}%\" cy=\"#{y}\" r=\"#{r}\" fill=\"var(--amber)\" stroke=\"var(--bg-surface)\" stroke-width=\"2\"/>#{lbl}"
    end.join

    train_dots = train_pts.map do |x, y, _|
      %(<circle cx="#{x}%" cy="#{y}" r="3.4" fill="var(--accent)" stroke="var(--bg-surface)" stroke-width="1.8"/>)
    end.join

    raw(<<~SVG)
      <div class="epoch-chart">
        <div class="epoch-plot" style="min-width:#{min_width}px">
          <svg width="100%" height="#{height}" role="img" aria-label="Courbe des pertes par époque" font-size="12" font-weight="500">
            #{grid_lines}
            <line x1="0" y1="#{bottom}" x2="100%" y2="#{bottom}" stroke="var(--border-strong)"/>
            #{x_labels}
            <svg width="100%" height="#{height}" viewBox="0 0 100 #{height}" preserveAspectRatio="none">
              #{train_poly}
              #{eval_poly}
            </svg>
            #{train_dots}
            #{eval_dots}
          </svg>
        </div>
      </div>
    SVG
  end

  def sparkline_svg(points_str, tone: "var(--accent)")
    raw(%(<svg width="72" height="24" viewBox="0 0 72 24" aria-hidden="true"><polyline fill="none" stroke="#{tone}" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" points="#{points_str}"/></svg>))
  end

  def short_date(dt)
    return "—" if dt.blank?
    dt.strftime("%d/%m/%Y %H:%M")
  end

  def format_usd(value)
    return "—" if value.blank?
    "$#{format('%.2f', value.to_f)}"
  end

  def cost_summary_cell(cost)
    return content_tag(:span, "—", class: "text-subtle") unless cost.is_a?(Hash) && (cost["direct_paid_usd"].present? || cost["total_api_equiv_usd"].present?)

    direct = cost["direct_paid_usd"]
    full = cost["total_api_equiv_usd"]
    agy = cost["antigravity_api_equiv_usd"]
    parts = []
    parts << content_tag(:div, format_usd(direct), style: "font-weight: 600") if direct.present?
    if full.present? && agy.to_f > 0
      parts << content_tag(:div, "API eq #{format_usd(full)}", class: "text-subtle", style: "font-size: 11px")
    elsif cost["colab_cu"].present?
      parts << content_tag(:div, "#{format('%.1f', cost['colab_cu'].to_f)} CU", class: "text-subtle", style: "font-size: 11px")
    end
    safe_join(parts)
  end

  def tool_label(code)
    case code.to_s
    when "aucun_outil" then "Parole seule (aucun_outil)"
    when "surligner_zone" then "Surligner une zone"
    when "tracer_fleche" then "Tracer une flèche"
    when "afficher_aplomb_support" then "Afficher l’aplomb du support"
    when "passer_en_mode_toucher", "activer_mode_toucher_cible" then "Passer en mode toucher"
    when "scene_spatiale" then "Scène spatiale paramétrique (M01)"
    when "batonnets_cailloux" then "Bâtonnets, cailloux & capsules (§ 0.6)"
    when "collections_bulles" then "Bulles de collections / paires (§ 0.6)"
    when "feuille_a_points" then "Feuille à points — subitisation (§ 0.6)"
    when "boite_de_5" then "Boîte à 5 (§ 0.6)"
    when "boite_de_10" then "Boîte à 10 / Double boîte (§ 0.6)"
    when "liaison_numerique" then "Liaison numérique (§ 0.6)"
    when "droite_numerique", "bande_numerique" then "Droite / Bande numérique (§ 0.6)"
    when "grille_de_nombres" then "Grille de nombres 0–99 + 100 (§ 0.6)"
    when "fagots_dizaines", "materiel_base_10" then "Fagots de dizaines / Base 10 (§ 0.6)"
    when "tableau_d_u" then "Tableau dizaines / unités d | u (§ 0.6)"
    when "diagramme_barres" then "Diagramme en barres (§ 0.6)"
    when "outils_specialises" then "Outils spécialisés (§ 0.6)"
    when "livre_images" then "Livre illustré et sens de lecture (Lecture CI)"
    when "frise_recit" then "Frise de récit et preuve (Lecture CI)"
    when "bande_syllabes" then "Bande syllabes et mots (Lecture CI)"
    when "cartes_lettres_sons" then "Cartes lettres, clavier et loupe muette (Lecture CI)"
    when "rail_fusion" then "Rail de fusion et cadre digramme (Lecture CI)"
    when "phrase_a_trous" then "Phrase, mots-outils et pronom (Lecture CI)"
    when "pc_duo_preuve" then "Duo de vues et butée commune (Pensée critique CI)"
    when "pc_tri_machine" then "Paniers de tri et machine secrète (Pensée critique CI)"
    when "pc_fait_bulles" then "Photo du réel et bulles d’histoires (Pensée critique CI)"
    when "pc_cachettes_volets" then "Cachettes opaques et volets (Pensée critique CI)"
    when "pc_temoin_acces" then "Accès témoin et obstacle opaque (Pensée critique CI)"
    when "pc_essai_comparateur" then "Prévision et comparateur d’essais (Pensée critique CI)"
    when "pc_gout_vs_essai" then "Goût personnel vs essai matériel (Pensée critique CI)"
    when "pc_solutions_contraintes" then "Multi-solutions et double contrainte (Pensée critique CI)"
    else code.to_s.presence || "—"
    end
  end
end
