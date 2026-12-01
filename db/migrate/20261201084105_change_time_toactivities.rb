class ChangeTimeToactivities < ActiveRecord::Migration[7.1]
  def change
    change_column :activities, :start_date, :datetime
    change_column :activities, :deatline_date, :datetime
  end
end
