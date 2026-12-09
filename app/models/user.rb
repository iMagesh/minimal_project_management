class User < ApplicationRecord
  DEFAULT_CREATOR_EMAIL = "maya.lin@example.com"

  has_many :created_projects, class_name: "Project", foreign_key: :creator_id, dependent: :nullify
  has_many :project_memberships, dependent: :destroy
  has_many :projects, through: :project_memberships
  has_many :assigned_tasks, class_name: "Task", foreign_key: :assignee_id, dependent: :nullify
  has_many :comments, foreign_key: :author_id, dependent: :destroy

  before_validation :normalize_email

  validates :name, presence: true
  validates :email, presence: true, uniqueness: { case_sensitive: false }
  validates :role, presence: true

  def self.default_creator
    find_by(email: DEFAULT_CREATOR_EMAIL) || order(:id).first
  end

  private

  def normalize_email
    self.email = email.to_s.strip.downcase if email.present?
  end
end
