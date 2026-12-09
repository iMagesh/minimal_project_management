class CreateTasks < ActiveRecord::Migration[8.1]
  def change
    create_table :tasks do |t|
      t.string :title, null: false
      t.string :state, null: false, default: "todo"
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.references :assignee, null: true, foreign_key: { to_table: :users, on_delete: :nullify }

      t.timestamps
    end
  end
end
