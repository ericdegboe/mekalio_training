require "test_helper"

class PublicationsTest < ActionDispatch::IntegrationTest
  setup do
    @category = PublicationCategory.create!(name: "Découvertes")
    @author = PublicationAuthor.create!(name: "Comité de lecture")
    @attributes = { title: "Un nouvel essai", category_id: @category.id, author_ids: [ @author.id ],
      summary: "Pourquoi recommencer ?", body: "## Un indice\n\n[passage-a-dix]\n\n## Un essai\n\n<script>alert(1)</script>" }
  end

  def sign_in(role = "admin")
    user = User.create!(email: "#{role}@example.test", role: role, name: "Test", active: true, password: "blog-test-password")
    post login_path, params: { email: user.email, password: "blog-test-password" }
  end

  test "KoniBench methodology links both ways and seeding preserves editorial changes" do
    seed = Rails.root.join("db/publications/konibench.rb")
    load seed
    article = Publication.published.find_by!(slug: "konibench")
    get blog_path
    assert_select ".post-card[href=?] h2", article_path(article.slug), article.title
    get article_path(article.slug)
    assert_response :success
    assert_select "article h1", article.title
    assert_select ".essay-copy figure.essay-ten", count: 1
    assert_select ".essay-copy table", count: 3
    assert_select ".essay-copy a[href=?]", konibench_path
    assert_select ".essay-copy a[href=?]", konibench_path(anchor: "resultats")
    assert_select "#references a[href='/lab/konibench-primary-v1-1.json']"
    assert_select "#references a[href='/lab/konibench-primary-v1.json']"
    %w[MRBench TutorBench DrawEduMath].each do |name|
      assert_select "#references a", /#{name}/
    end

    article.update!(title: "Relecture en cours", published_at: nil)
    assert_no_difference("Publication.count") { load seed }
    assert_equal "Relecture en cours", article.reload.title
    assert_nil article.published_at
    get konibench_path
    assert_select "a[href=?]", article_path(article.slug), count: 0
  end

  test "blog lists all published articles newest first with category, date and title on each card" do
    first = Publication.create!(@attributes.merge(published_at: 2.days.ago, featured: "1", cover: "lecture"))
    second = Publication.create!(@attributes.merge(published_at: 1.day.ago, category: PublicationCategory.create!(name: "Ailleurs")))
    draft = Publication.create!(title: "En cours")
    scheduled = Publication.create!(@attributes.merge(published_at: 1.day.from_now, featured: "1"))
    assert_not_equal first.slug, second.slug

    get root_path
    assert_select ".post-collection .post-card", count: 2
    get blog_path
    assert_response :success
    assert_select ".blog-index > h1", "Blog"
    assert_select ".blog-index p, .post-feature, .post-filters", count: 0
    assert_select ".blog-index .post-card", count: 2
    assert_select ".post-card:first-child[href=?]", article_path(second.slug)
    assert_select ".post-card[href=?]", article_path(first.slug) do
      assert_select ".post-photo img[src='/lab/lecture.webp']"
      assert_select ".post-caption .post-meta span", @category.name
      assert_select ".post-caption time[datetime]"
      assert_select ".post-caption h2", first.title
    end
    get blog_path(categorie: "decouvertes")
    assert_select ".post-card", count: 1
    assert_select ".post-card[href=?]", article_path(first.slug)
    get article_path(first.slug)
    assert_response :success
    assert_select "#links a[aria-current=page]", "Blog"
    assert_select "body.journal .essay-heading" do
      assert_select "h1 + p + .post-meta span", @category.name
      assert_select "h1 + p + .post-meta time[datetime]"
      assert_select ".essay-byline, .essay-share", count: 0
      assert_select "button", text: "Partager", count: 0
      assert_select "span", text: /Comité de lecture/, count: 0
    end
    assert_select ".post-collection .post-card[href=?]", article_path(second.slug) do
      assert_select ".post-photo img"
      assert_select ".post-caption .post-meta span", "Ailleurs"
      assert_select ".post-caption time[datetime]"
      assert_select ".post-caption h3", second.title
    end
    assert_select ".essay-ten button"
    assert_select ".essay-copy script", count: 0
    assert_select ".essay-sections a", count: 2
    assert_select ".post-card", count: 1
    [ draft, scheduled ].each do |hidden|
      get article_path(hidden.slug)
      assert_response :not_found
    end
    travel 2.days do
      get blog_path
      assert_select ".post-card:first-child[href=?]", article_path(scheduled.slug)
    end
  end

  test "admins preview without writing, schedule, publish, unpublish and delete" do
    sign_in
    get admin_publications_path
    assert_response :success
    get new_admin_publication_path
    assert_response :success
    assert_select "button[name=intent][value=preview][formtarget=_blank]"
    assert_no_difference "Publication.count" do
      post admin_publications_path, params: { publication: @attributes, intent: "preview" }
      assert_response :success
      assert_select ".essay-preview"
    end
    post admin_publications_path, params: { publication: { title: "Mon brouillon" }, intent: "draft" }
    article = Publication.last
    assert_redirected_to edit_admin_publication_path(article)
    follow_redirect!
    assert_response :success
    patch admin_publication_path(article), params: { publication: @attributes.merge(body: ""), intent: "publish" }
    assert_response :unprocessable_entity
    assert_select "button[value=publish]"
    assert_nil article.reload.published_at
    assert_empty article.authors
    patch admin_publication_path(article), params: { publication: @attributes, intent: "schedule", schedule: "2000-01-01T08:00" }
    assert_response :unprocessable_entity
    assert_empty article.reload.authors
    patch admin_publication_path(article), params: { publication: @attributes, intent: "schedule", schedule: 1.day.from_now.strftime("%Y-%m-%dT%H:%M") }
    assert_redirected_to edit_admin_publication_path(article)
    assert_equal "Programmé", article.reload.status
    get preview_admin_publication_path(article)
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select ".essay-preview"
    patch admin_publication_path(article), params: { publication: { title: "Un changement", author_ids: [ "" ] }, intent: "preview" }
    assert_select "h1", "Un changement"
    assert_equal [ @author ], article.reload.authors
    assert_equal "Un nouvel essai", article.title
    patch admin_publication_path(article), params: { publication: @attributes, intent: "publish" }
    get article_path(article.slug)
    assert_response :success
    patch admin_publication_path(article), params: { publication: @attributes, intent: "draft" }
    get article_path(article.slug)
    assert_response :not_found
    assert_difference "Publication.count", -1 do
      delete admin_publication_path(article)
    end
  end

  test "cover uploads remain private until publication" do
    sign_in
    upload = Rack::Test::UploadedFile.new(Rails.public_path.join("lab/lecture.webp"), "image/webp")
    post admin_publications_path, params: { publication: @attributes.merge(upload: upload), intent: "draft" }
    article = Publication.last
    get article_cover_path(article.slug)
    assert_response :not_found
    patch admin_publication_path(article), params: { publication: @attributes, intent: "publish" }
    get article_cover_path(article.slug)
    assert_response :success
    assert_equal "image/webp", response.media_type
    invalid = Rack::Test::UploadedFile.new(Rails.public_path.join("lab/favicon.svg"), "image/png")
    patch admin_publication_path(article), params: { publication: @attributes.merge(upload: invalid), intent: "save" }
    assert_response :unprocessable_entity
    assert_equal "image/webp", article.reload.image.mime
  end

  test "authors and categories can be managed while protecting referenced entries" do
    sign_in
    [ ["categories", PublicationCategory], ["auteurs", PublicationAuthor] ].each do |kind, klass|
      list = admin_publication_credits_path(kind: kind)
      get list
      assert_response :success
      post list, params: { name: "Nouveau" }
      item = admin_publication_credit_path(kind: kind, id: klass.find_by!(name: "Nouveau").id)
      patch item, params: { name: "Autre" }
      assert klass.exists?(name: "Autre")
      assert_difference "#{klass}.count", -1 do
        delete item
      end
    end
    article = Publication.create!(@attributes)
    delete admin_publication_credit_path(kind: "auteurs", id: @author.id)
    assert_equal [ @author ], article.reload.authors
  end

  test "visitors and read only viewers cannot publish" do
    get admin_publications_path
    assert_redirected_to login_path
    sign_in "viewer"
    get admin_publications_path
    assert_response :success
    assert_select "a[href=?]", new_admin_publication_path, count: 0
    assert_no_difference "Publication.count" do
      post admin_publications_path, params: { publication: @attributes, intent: "publish" }
    end
    assert_redirected_to admin_root_path
  end
end
