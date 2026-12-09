class Project < ApplicationRecord
  PROJECT_TYPES = %w[client_billable internal_sandbox open_source].freeze
  STATUSES = %w[active archived].freeze

  belongs_to :creator, class_name: "User", optional: true
  has_many :project_memberships, dependent: :destroy
  has_many :members, through: :project_memberships, source: :user
  has_many :tasks, dependent: :destroy
  has_many :comments, through: :tasks

  validates :name, presence: true, uniqueness: true
  validates :project_type, presence: true, inclusion: { in: PROJECT_TYPES }
  validates :estimated_time, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :status, presence: true, inclusion: { in: STATUSES }

  def creator_included_in_members?
    return false if creator_id.blank?

    members.exists?(id: creator_id)
  end
end
