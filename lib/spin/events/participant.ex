defmodule Spin.Events.Participant do
  use Ecto.Schema
  import Ecto.Changeset

  schema "participants" do
    field :display_name, :string
    field :guest_key, :string
    field :joined_at, :utc_datetime

    belongs_to :event, Spin.Events.Event
    belongs_to :user, Spin.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(participant, attrs) do
    participant
    |> cast(attrs, [:display_name])
    |> Spin.Names.validate(:display_name)
    |> unique_constraint([:event_id, :display_name])
    |> unique_constraint([:event_id, :user_id])
    |> unique_constraint([:event_id, :guest_key])
  end
end
