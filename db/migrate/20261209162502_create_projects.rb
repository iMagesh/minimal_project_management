class CreateProjects < ActiveRecord::Migration[8.1]
  def change
    create_table :projects do |t|
      t.string :name, null: false
      t.string :project_type, null: false
      t.decimal :estimated_time, precision: 8, scale: 2, null: false
      t.string :status, null: false, default: "active"
      t.references :creator, null: true, foreign_key: { to_table: :users }

      t.timestamps
    end

    # Intentionally non-unique index on name so duplicate/case-variant and
    # concurrent POST /projects edge cases remain observable.
    add_index :projects, :name
  end
end
