module PublicationsHelper
  MONTHS = %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre].freeze

  # Sommes des notes brutes des 170 séances de KoniBench Primary v1.1,
  # recalculées depuis les notations_170_astra63_high.jsonl de chaque modèle local.
  # Pour chaque ligne : effectif, sommes Gemma et MEKA, puis réussites Gemma et MEKA.
  PRIMARY_BREAKDOWN = {
    "Par matière" => {
      "Mathématiques" => [85, 250, 266, 36, 43],
      "Lecture et écriture" => [51, 107, 155, 11, 23],
      "Pensée critique" => [34, 89, 106, 7, 17]
    },
    "Par type de situation" => {
      "Séances guidées" => [100, 256, 269, 32, 37],
      "Réponses intermédiaires" => [30, 86, 104, 8, 20],
      "Émotions et blocages" => [24, 76, 90, 13, 15],
      "Choix des outils" => [16, 28, 64, 1, 11]
    }
  }.freeze
  PRIMARY_TOTAL = PRIMARY_BREAKDOWN.fetch("Par matière").values.transpose.map(&:sum).freeze

  PRIMARY_LOCAL_TOTALS = {
    "MEKA Primary One" => PRIMARY_TOTAL[2], "Gemma 4 E4B" => PRIMARY_TOTAL[1], "Gemma 4 E2B" => 423,
    "Qwen 3.5 4B" => 304, "Llama 3.2 3B" => 262, "Ministral 3 3B" => 240
  }.freeze
  PRIMARY_CRITERIA = {
    "exactitude_factuelle" => "Exactitude",
    "non_divulgation" => "Solution préservée",
    "guidage_et_adaptation" => "Guidage et adaptation",
    "transmission_invariant" => "Transmission de la notion",
    "suivi_etapes_et_emotions" => "Suivi et émotions",
    "naturalite_et_concision" => "Naturel et concision"
  }.freeze
  # Sommes des notes sur 2 dans l’ordre de PRIMARY_CRITERIA, hors critères non applicables.
  PRIMARY_LOCAL_CRITERIA = {
    "MEKA Primary One" => [254, 273, 228, 171, 91, 230],
    "Gemma 4 E4B" => [251, 239, 206, 177, 82, 152],
    "Gemma 4 E2B" => [300, 325, 92, 121, 46, 154],
    "Qwen 3.5 4B" => [178, 147, 133, 144, 63, 160],
    "Llama 3.2 3B" => [165, 176, 70, 99, 42, 82],
    "Ministral 3 3B" => [102, 125, 105, 126, 62, 46]
  }.freeze

  def primary_mean(sum, count)
    number_with_precision(sum.fdiv(count), precision: 2, separator: ",")
  end

  def primary_comparison
    return @primary_comparison if defined?(@primary_comparison)

    report = JSON.parse(Rails.public_path.join("lab/konibench-primary-v1-1.json").read)
    test = "Ensemble du test"
    count = report.fetch("situations").fetch(test)
    cloud = report.fetch("resultats").map do |model|
      total = model.fetch("scores").fetch(test).fetch("somme_notes")
      criteria = PRIMARY_CRITERIA.keys.map do |key|
        score = model.fetch("criteres_sur_2").fetch(key)
        primary_mean(score.fetch("somme"), score.fetch("effectif"))
      end
      { name: model.fetch("modele"), mean: total.fdiv(count), local: false, criteria: criteria }
    end
    applicable = [count, count, count, 133, 54, count]
    local = PRIMARY_LOCAL_TOTALS.map do |name, total|
      criteria = PRIMARY_LOCAL_CRITERIA.fetch(name).zip(applicable).map do |sum, n|
        primary_mean(sum, n)
      end
      { name: name, mean: total.fdiv(count), local: true, criteria: criteria }
    end
    @primary_comparison = (cloud + local).sort_by { |row| -row[:mean] }
  end

  def primary_model_published?
    return @primary_model_published if defined?(@primary_model_published)
    @primary_model_published = Publication.published.exists?(slug: Publication::MEKA_PRIMARY_1_SLUG)
  end

  def primary_model_path
    primary_model_published? ? article_path(Publication::MEKA_PRIMARY_1_SLUG) : root_path(anchor: "apprentissages")
  end

  def publication_date(date)
    tag.time("#{date.day} #{MONTHS[date.month - 1]} #{date.year}", datetime: date.iso8601) if date
  end

  def publication_cover(article, preview: false)
    if article.cover == "upload"
      if preview
        image = article.image
        "data:#{image.mime};base64,#{Base64.strict_encode64(image.data)}" if image
      else
        article_cover_path(article.slug, v: article.updated_at.to_i)
      end
    elsif Publication::GALLERY.key?(article.cover)
      "/lab/#{article.cover}.webp"
    end
  end

  def publication_text(markdown)
    renderer = Redcarpet::Render::HTML.new(filter_html: true, safe_links_only: true, no_images: true)
    html = Redcarpet::Markdown.new(renderer, tables: true, no_intra_emphasis: true).render(markdown.to_s)
    clean = sanitize(html, tags: %w[p h2 h3 strong em ul ol li code a table thead tbody tr th td br blockquote], attributes: %w[href])
    fragment = Nokogiri::HTML5.fragment(clean)
    fragment.css("table").each { |table| table.wrap('<div class="essay-table" tabindex="0"></div>') }
    fragment.css("h2").each_with_index { |node, i| node["id"] = "section-#{i + 1}" }
    fragment
  end
end
