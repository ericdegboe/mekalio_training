class CurriculumMarkdown < Redcarpet::Render::HTML
  def initialize(anchors)
    super(escape_html: true, no_images: true, safe_links_only: true)
    @anchors = anchors
  end

  def link(url, _title, label)
    # Source PDFs and programme files live on the author's Mac. Only the three
    # documents in this review have a destination in the application.
    target = @anchors[url]
    target ? %(<a href="#{ERB::Util.html_escape(target)}">#{label}</a>) : label
  end

  def header(text, level)
    depth = [ level + 2, 6 ].min
    "<h#{depth}>#{text}</h#{depth}>"
  end
end
