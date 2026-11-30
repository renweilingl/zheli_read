class CreateActivities < ActiveRecord::Migration[7.1]
  def change
    create_table :activities do |t|
      t.string :content
      t.string :link_img

      t.date :start_date
      t.date :deatline_date
      t.timestamps
    end
  end
end
