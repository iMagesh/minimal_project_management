class Comment < ApplicationRecord
  belongs_to :task
  belongs_to :author, class_name: "User"

  delegate :project, to: :task

  validates :body, presence: true
end
