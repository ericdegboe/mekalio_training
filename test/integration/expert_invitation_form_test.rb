require "test_helper"

class ExpertInvitationFormTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(name: "Admin", email: "admin@invitation.example", role: "admin", password: "mot-de-passe-test")
    @viewer = User.create!(name: "Observatrice", email: "obs@invitation.example", role: "viewer", password: "mot-de-passe-test")
  end

  test "admin opens a dedicated form and creates a shareable activation link" do
    sign_in(@admin)
    get admin_experts_path
    assert_select "a[href=?]", new_admin_expert_path
    assert_select "form[action=?]", admin_experts_path, count: 0

    get new_admin_expert_path
    assert_response :success
    assert_select "form[action=?] select[name=role] option[selected][value=teacher]", admin_experts_path
    assert_difference("User.count", 1) do
      post admin_experts_path, params: { name: "Fatou", email: "fatou@invitation.example", role: "teacher", specialty: "Lecture" }
    end
    assert_redirected_to admin_experts_path
    invited = User.find_by!(email: "fatou@invitation.example")
    assert_equal @admin, invited.invited_by
    assert_predicate invited, :invitation_pending?
    follow_redirect!
    assert_select "button[data-copy-text=?]", invitation_url(invited.invitation_token)
  end

  test "invalid input stays on the invitation form with the chosen role and values" do
    sign_in(@admin)
    assert_no_difference("User.count") do
      post admin_experts_path, params: { name: "Mariam", email: @admin.email, role: "viewer", specialty: "CI" }
    end
    assert_response :unprocessable_entity
    assert_select '[role=alert]', /adresse e-mail est déjà utilisée/
    assert_select 'input[name=name][value=Mariam]'
    assert_select 'input[name=email][aria-invalid=true][value=?]', @admin.email
    assert_select 'input[name=specialty][value=CI]'
    assert_select 'option[selected][value=viewer]'
  end

  test "observers can view the list but cannot see or submit the invitation form" do
    sign_in(@viewer)
    get admin_experts_path
    assert_response :success
    assert_select "a[href=?]", new_admin_expert_path, count: 0
    get new_admin_expert_path
    assert_response :redirect
    assert_no_difference("User.count") do
      post admin_experts_path, params: { name: "Un tiers", email: "tiers@invitation.example", role: "teacher" }
    end
    assert_response :redirect
  end

  private

  def sign_in(user)
    post login_path, params: { email: user.email, password: "mot-de-passe-test" }
  end
end
