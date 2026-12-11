module Expert::MissionsHelper
  def mission_scope_label(mission)
    codes = mission.notion_codes
    codes.size > 3 ? "#{codes.size} notions" : codes.join(" · ")
  end

  def current_notion_code(mission, item)
    case item
    when CurriculumUnitVersion, Exercise then item.notion.code
    when TrainingExample then item.dataset_version.notion.code
    else mission.notion.code
    end
  end

  def mission_item_option(item, index, review)
    label = case item
            when CurriculumUnitVersion then "#{item.notion.code} · #{item.title} · v#{item.version_number}"
            when Exercise then "#{item.code} · #{item.title}"
            when TrainingExample then item.code
            when BlindDuelItem then item.case_code
            end
    "#{index + 1}. #{label}#{' · avis enregistré' if review&.submitted?}"
  end

  def pedagogical_tool_effect(code)
    case code
    when "aucun_outil" then "Parole seule. L’image reste identique."
    when "relire_consigne_lentement" then "La consigne est relue lentement à voix haute."
    when "afficher_aplomb_support" then "Deux lignes verticales en pointillés prolongent les bords du support."
    when "activer_mode_toucher_cible", "passer_en_mode_toucher" then "L’enfant peut toucher directement l’emplacement de destination."
    when "animer_modele_glisser" then "Une petite main montre le geste de glisser dans un coin neutre."
    when "surligner_repere" then "Un halo temporaire attire l’attention sur le repère demandé."
    when "afficher_repere_droit" then "Un ruban apparaît au bord droit de l’écran."
    when "afficher_mini_exemple_gauche_droite" then "Un cadre distinct montre une étoile à gauche, une fleur au centre et une lune à droite."
    when "afficher_mini_exemple_entre" then "Un cadre distinct présente une étoile à gauche, un rond entre les deux formes et un carré à droite."
    else "Effet non documenté pour cette situation."
    end
  end
end
