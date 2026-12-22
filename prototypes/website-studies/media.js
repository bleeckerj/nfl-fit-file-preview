import { captions } from './captions.js'

export const delivery = id => 'https://imagedelivery.net/gaLGizR3kCgx5yRLtiRIOw/' + id + '/full'

export const images = {
  "browse": {
    "id": "0c17a4ad-937c-433a-69da-91a687e8a600",
    "width": 1760,
    "height": 432
  },
  "coast": {
    "id": "d7c597b6-bb84-4d14-4857-9e636aae1800",
    "width": 1880,
    "height": 1400
  },
  "grind": {
    "id": "d0f6fccc-b8cc-4c3e-451c-b63b8104d100",
    "width": 1880,
    "height": 1400
  },
  "relief": {
    "id": "48c559c7-80d9-46ee-56e2-81ef22067400",
    "width": 1880,
    "height": 1400
  },
  "mountain": {
    "id": "84925cdb-56a4-45c7-fd9b-0d9576b8ce00",
    "width": 1880,
    "height": 1400
  },
  "frame": {
    "id": "1166f616-235f-419a-b136-0fcf7f1ae500",
    "width": 2300,
    "height": 1620
  },
  "print": {
    "id": "0f2b8363-978b-42ab-17b9-f8ae037e3300",
    "width": 2400,
    "height": 2492
  },
  "elevation": {
    "id": "ecbdb34f-3a1f-437a-f5ae-df49560eaa00",
    "width": 1880,
    "height": 1400
  },
  "power": {
    "id": "30a085c5-35bd-4ef6-0ab8-628546db7e00",
    "width": 1880,
    "height": 1400
  },
  "heart": {
    "id": "ab0b724d-e929-4e06-7886-c6aa1404c500",
    "width": 1880,
    "height": 1400
  },
  "plot0": {
    "id": "4ae90758-76b7-46ec-93fc-812331f07100",
    "width": 1560,
    "height": 162
  },
  "plot1": {
    "id": "5930a224-634b-41cf-e562-7490e7e16700",
    "width": 1560,
    "height": 162
  },
  "plot2": {
    "id": "84619f77-b4e0-470d-e4de-8f4b7d539900",
    "width": 1560,
    "height": 162
  },
  "workspace": {
    "id": "e9b896c6-3e26-4947-2f50-0fb198bdc300",
    "width": 2800,
    "height": 1768
  },
  "panes": {
    "id": "bc4f99aa-f044-4331-d0af-125655e21500",
    "width": 2400,
    "height": 1600
  }
}

export const photos = Object.fromEntries(Object.entries(images).map(([key, image]) =>
  [key, { ...captions[key], ...image }]
))
