class Task < ApplicationRecord
  STATES = %w[todo in_progress done].freeze

  belongs_to :project
  belongs_to :assignee, class_name: "User", optional: true
  has_many :comments, dependent: :destroy

  validates :title, presence: true
  validates :state, presence: true, inclusion: { in: STATES }

  def done?
    state == "done"
  end

  def toggled_state
    done? ? "todo" : "done"
  end
end
