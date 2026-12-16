all: 

up:
	docker compose up --build -d

down:
	docker compose down

migrate-up:
	docker compose run --rm migrate

migrate-down:
	docker compose run --rm --entrypoint sh migrate -c 'migrate -path=/migrations -database="$$DATABASE_URL" down 1'

migrate-test-up:
	docker compose run --rm migrate sh -c 'migrate -path=/migrations -database="$$DATABASE_URL" up'

enter-db:
	docker compose exec database psql -U postgres -d postgres

test:
	go test ./...

run:
	docker compose up

swag:
	swag init -g ./api/main.go -o ./api/docs --parseDependency --parseInternal