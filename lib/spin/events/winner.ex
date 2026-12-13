defmodule Spin.Events.Winner do
  use Ecto.Schema
  import Ecto.Changeset

  schema "winners" do
    field :display_name, :string
    field :spun_at, :utc_datetime

    belongs_to :event, Spin.Events.Event
    belongs_to :participant, Spin.Events.Participant

    timestamps(type: :utc_datetime)
  end

  def changeset(winner, attrs) do
    winner
    |> cast(attrs, [:display_name, :spun_at, :participant_id])
    |> validate_required([:display_name, :spun_at])
    |> validate_length(:display_name, max: 16)
  end
end
