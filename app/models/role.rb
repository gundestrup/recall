# == Schema Information
# Schema version: 20261215000000
#
# Table name: roles
# Database name: primary
#
#  id          :integer          not null, primary key
#  description :text
#  hierarchy   :integer          default(0)
#  name        :string           not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#
# Indexes
#
#  index_roles_on_name  (name) UNIQUE
#
class Role < ApplicationRecord
  has_many :user_roles
  has_many :users, through: :user_roles

  validates :name, presence: true
  validates :name, uniqueness: { case_sensitive: false }
  validates :description, presence: true

  def to_s
    name
  end
end
