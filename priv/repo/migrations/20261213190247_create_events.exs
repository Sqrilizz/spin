defmodule Spin.Repo.Migrations.CreateEvents do
  use Ecto.Migration

  def change do
    create table(:events) do
      add :title, :string, null: false
      add :code, :string, null: false
      add :description, :string
      add :host_id, references(:users, on_delete: :delete_all), null: false
      add :registration_open, :boolean, default: true, null: false
      add :allow_rename, :boolean, default: true, null: false
      add :spin_duration, :integer, default: 6000, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:events, [:code])
    create index(:events, [:host_id])

    create table(:participants) do
      add :event_id, references(:events, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :display_name, :citext, null: false
      add :joined_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:participants, [:event_id, :user_id])
    create unique_index(:participants, [:event_id, :display_name])
    create index(:participants, [:event_id])

    create table(:winners) do
      add :event_id, references(:events, on_delete: :delete_all), null: false
      add :participant_id, references(:participants, on_delete: :nilify_all)
      add :display_name, :citext, null: false
      add :spun_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:winners, [:event_id, :spun_at])
  end
end
