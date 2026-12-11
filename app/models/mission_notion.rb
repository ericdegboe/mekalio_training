# Additional notions in a mission. Its original notion stays in missions.notion_id.
class MissionNotion < ApplicationRecord
  belongs_to :mission
  belongs_to :notion
end
