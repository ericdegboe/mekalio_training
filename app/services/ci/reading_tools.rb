# frozen_string_literal: true

# Gestures from programme/lecture_ci/referentiel_outils_et_gabarit_lecture_ci.md.
# The tools know neither the solution nor the pupil's choice. The guidance
# controller decides separately whether a demonstration is allowed.
class Ci::ReadingTools
  # Use reviewed syllable boundaries. A regular expression cannot reliably
  # identify them, especially for words with silent endings.
  SYLLABLES = {
    "balai" => %w[ba lai], "ananas" => %w[a na nas], "domino" => %w[do mi no],
    "bâton" => %w[bâ ton], "papillon" => %w[pa pil lon], "bateau" => %w[ba teau],
    "bébé" => %w[bé bé], "papa" => %w[pa pa], "papi" => %w[pa pi],
    "polo" => %w[po lo], "télé" => %w[té lé], "épi" => %w[é pi],
    "café" => %w[ca fé], "coco" => %w[co co], "képi" => %w[ké pi],
    "colis" => %w[co lis], "tapis" => %w[ta pis], "salut" => %w[sa lut],
    "habit" => %w[ha bit], "héros" => %w[hé ros], "tunique" => %w[tu nique],
    "radis" => %w[ra dis], "kiwi" => %w[ki wi], "zéro" => %w[zé ro],
    "yoyo" => %w[yo yo], "taxi" => %w[ta xi], "papaye" => %w[pa paye],
    "bazar" => %w[ba zar]
  }.freeze

  def self.options(task)
    item = task.fetch(:item)
    return [] unless item[:ui] == "lecture"

    new(item).options
  end

  def initialize(item)
    @scene = item.fetch(:scene)
    @text = @scene[:text]
    @pictures = @scene[:pictures]
    @audio = item[:audio]
    @prompt = item.fetch(:prompt)
    # The source sometimes lists the target first. Keep the workshop order
    # independent even when resuming a session.
    @choices = item.fetch(:options).sort
    @tools = []
  end

  def options
    if @scene[:people]
      timeline
      album("portraits")
    elsif @scene[:book]
      offer("livre_images", "Tourne le livre", "Fais tourner la couverture. Compare le ciel et le sol.",
            mode: "couverture", icon: @scene[:book])
    elsif @scene[:line]
      offer("livre_images", "Le chemin du doigt", "Fais avancer le point en partant de la gauche.",
            mode: "ligne", size: @scene[:line].length)
      follow(@scene[:line].join(" "))
    elsif @scene[:counter]
      rhythm
    elsif @scene.key?(:order)
      assembly
    elsif @text
      printed
    elsif @pictures
      album("images")
    else
      offer("cartes_lettres_sons", "Les cartes de sons", "Touche une carte et observe chaque lettre.",
            mode: "cartes", choices: @choices)
      if @choices.all? { |word| word.length == 2 }
        offer("rail_fusion", "Attache les sons", "Choisis une syllabe. Rapproche ses deux lettres.",
              mode: "syllabe", choices: @choices)
      end
    end

    # Never speak the text to decode in a silent activity,
    # even in slow playback mode.
    offer("ecoute_lente", "À ton rythme", "Écoute une fois lentement, puis à vitesse normale.",
          speech: @audio || @prompt)
    @tools
  end

  private

  def offer(name, title, description, **data)
    @tools << { name: name, title: title, description: description, data: data }
  end

  def album(mode)
    if mode == "portraits"
      offer("livre_images", "Les prénoms", "Touche un portrait pour écouter son prénom.",
            mode: mode, names: @choices)
    else
      offer("livre_images", "Le nom des images", "Écoute les noms des images une par une.",
            mode: mode, pictures: @pictures.sort)
    end
  end

  def timeline
    # Show only numbers. Use audio clips from the question without
    # binding any action to the correct pictures.
    story = @audio.delete_suffix(@prompt).strip
    steps = story.split(/(?<=[.!?])\s+|,\s+(?=puis |ensuite |la pomme )|\s+(?=et (?:enlève|enfin) )/i)
    offer("frise_recit", "L’histoire par étapes", "Touche les numéros pour réécouter les moments du récit.",
          clips: steps, question: @prompt)
  end

  def rhythm
    word = @scene[:counter] == "mot"
    offer("bande_syllabes", word ? "Les mots entiers" : "Les syllabes",
          word ? "Pose une barre par mot, même pour les petits mots." : "Frappe une fois par syllabe.",
          unit: @scene[:counter], speech: @audio)
    offer("rythme_temoin", "Un autre exemple",
          word ? "Suis une barre par mot sur un autre exemple." : "Suis un rond par syllabe sur un autre exemple.",
          unit: @scene[:counter], parts: word ? %w[Mila joue ici] : %w[mo to])
  end

  def assembly
    if @pictures
      timeline
      offer("ordonner_images", "Mes images", "Touche les images dans l’ordre. Tu peux recommencer.",
            pictures: @pictures.sort, speech: @audio)
    elsif @scene[:order] == " "
      offer("phrase_a_trous", "Mon brouillon", "Choisis les mots un par un et relis ta phrase.",
            mode: "phrase", parts: @choices.first.split.sort, speech: @audio)
    else
      # All choices are permutations of one multiset. Keep repeated letters
      # without exposing a full permutation.
      letters = @choices.first.chars.sort
      offer("rail_fusion", "Le train des lettres", "Pose les lettres sur le rail. Essaie de les lire ensemble.",
            mode: "dictee", parts: letters, speech: @audio)
      offer("cartes_lettres_sons", "Mes lettres", "Touche une lettre pour la regarder de près.",
            mode: "cartes", choices: letters.uniq)
    end
  end

  def follow(text)
    offer("suivre_ligne", "Le doigt lecteur", "Touche les mots un à un en suivant la ligne.",
          lines: text.split("\n").map(&:split))
  end

  def printed
    if @text.include?("___")
      digraph = !@audio.nil?
      offer("phrase_a_trous", digraph ? "Les lettres ensemble" : "Une place à remplir",
            digraph ? "Place deux lettres ensemble. Relis le mot obtenu." : "Essaie une carte dans la place vide et relis.",
            mode: "trou", frame: @text, choices: @choices)
      follow(@text) unless digraph
    elsif @text.include?(".")
      follow(@text)
      offer("frise_recit", "Les phrases indices", "Touche une phrase pour la lire seule. Cherche qui fait l’action.",
            sentences: @text.split(/(?<=\.)\s+/))
    elsif @text.length == 1
      offer("cartes_lettres_sons", "Deux écritures", "Pose une carte près du modèle. Compare les deux formes.",
            mode: "casse", model: @text, choices: @choices)
    else
      word = @text.split.last
      offer("cartes_lettres_sons", "La loupe des lettres", "Touche une lettre pour la voir en grand. Essaie de la cacher.",
            mode: "loupe", word: word)
      if SYLLABLES.key?(word)
        offer("surligner_syllabes", "Les morceaux du mot", "Suis les arcs, puis réunis les morceaux.",
              parts: SYLLABLES.fetch(word).dup)
      end
    end
  end
end
