class RecordReviewOrigins < ActiveRecord::Migration[8.0]
  class LocalUser < ActiveRecord::Base
    self.table_name = "users"
  end

  def up
    add_column :users, :demo_account, :boolean, default: false, null: false
    add_column :teacher_reviews, :origin, :string, default: "teacher", null: false
    LocalUser.reset_column_information

    # An existing installation may already have replaced the starter credentials.
    [
      ["eric@mekalio.org", "ADM-01", "mekalio-admin-2026"],
      ["awa.prof@mekalio.org", "ENS-01", "mekalio-prof-2026"],
      ["koffi.prof@mekalio.org", "ENS-02", "mekalio-prof-2026"],
      ["observateur@mekalio.org", "OBS-01", "mekalio-view-2026"]
    ].each do |email, code, starter_password|
      user = LocalUser.find_by(email: email, code: code)
      user.update_column(:demo_account, true) if user && BCrypt::Password.new(user.password_digest) == starter_password
    end
    LocalUser.where(email: "nadia.prof@mekalio.org", code: "ENS-03", invitation_token: "inv-nadia-mekalio-ci-2026")
             .update_all(demo_account: true, invitation_token: SecureRandom.urlsafe_base64(24))

    execute <<~SQL
      UPDATE teacher_reviews AS review SET origin = CASE
        WHEN users.demo_account THEN 'unverified' ELSE 'staff' END
      FROM users WHERE users.id = review.user_id AND (users.demo_account OR users.role <> 'teacher')
    SQL

    # Legacy samples can be identified independently of the account's current password.
    # The original importer backdated each review by a known number of whole hours.
    execute <<~SQL
      UPDATE teacher_reviews AS review SET origin = 'demo'
      FROM missions, users
      WHERE missions.id = review.mission_id AND users.id = review.user_id
        AND users.code = 'ENS-01' AND users.email = 'awa.prof@mekalio.org'
        AND review.status = 'submitted'
        AND ABS(EXTRACT(EPOCH FROM (review.created_at - review.submitted_at)) -
          CASE
            WHEN missions.code = 'MIS-N01-DUEL' AND review.review_type = 'blind_duel'
              AND review.duration_seconds IN (95,113,131) AND review.payload->>'blind_note' IN
              ('A colle exactement au geste observé sans souffler la réponse. B mentionne un repère absent de la consigne.',
               'Les deux aides sont courtes et bienveillantes, légère préférence pour la formulation la plus directe.')
              THEN 3600 * (4 - ((review.duration_seconds - 95) / 18))
            WHEN missions.code = 'MIS-N01-EX' AND review.review_type = 'exercise_review'
              AND review.duration_seconds IN (70,82,94,106) AND review.payload->>'comment' =
                'Consigne très claire pour une classe de CI, le dessin permet de distinguer tout de suite l’objet cible.'
              THEN 3600 * (20 - ((review.duration_seconds - 70) / 12))
            WHEN missions.code = 'MIS-N01-AIDE' AND review.review_type = 'spontaneous_help'
              AND review.duration_seconds = 130 AND review.payload->>'spontaneous_message' =
                'Regarde bien où se trouve le plateau de la table, puis cherche juste en dessous entre les pieds.'
              THEN 3600 * CASE review.payload->>'decision' WHEN 'garder' THEN 10 WHEN 'reformuler' THEN 9 END
          END) < 5
    SQL
  end

  def down
    remove_column :teacher_reviews, :origin
    remove_column :users, :demo_account
  end
end
