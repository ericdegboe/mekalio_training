module PublicationsHelper
  MONTHS = %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre].freeze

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
