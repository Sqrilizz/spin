defmodule Spin.Repo.Migrations.AddGuestParticipants do
  use Ecto.Migration

  def up do
    drop index(:participants, [:event_id, :user_id])

    alter table(:participants) do
      add :guest_key, :string
    end

    execute "ALTER TABLE participants ALTER COLUMN user_id DROP NOT NULL"

    execute "ALTER TABLE participants DROP CONSTRAINT participants_user_id_fkey"

    execute """
    ALTER TABLE participants
    ADD CONSTRAINT participants_user_id_fkey
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL
    """

    create unique_index(:participants, [:event_id, :user_id], where: "user_id IS NOT NULL")
    create unique_index(:participants, [:event_id, :guest_key], where: "guest_key IS NOT NULL")
  end

  def down do
    drop_if_exists unique_index(:participants, [:event_id, :guest_key])
    drop_if_exists unique_index(:participants, [:event_id, :user_id])
    drop index(:participants, [:event_id, :user_id])

    execute "ALTER TABLE participants DROP CONSTRAINT participants_user_id_fkey"

    execute """
    ALTER TABLE participants
    ADD CONSTRAINT participants_user_id_fkey
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    """

    alter table(:participants) do
      remove :guest_key
      modify :user_id, :bigint, null: false
    end

    create unique_index(:participants, [:event_id, :user_id])
  end
end
