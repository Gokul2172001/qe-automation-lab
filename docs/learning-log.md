# Learning Log

A dated record of what I did, what broke, how I fixed it, and what I can now explain.
Entries are written after the work, in order, and are not cleaned up afterwards.

---

## 2026-11-22: Repo setup

**Goal:** create a public repo that can grow into a full QE platform.

**What I did**
- Created `qe-automation-lab` on GitHub with a README, Node `.gitignore` and MIT license.
- Cloned it, set my Git identity, and worked on a branch (`chore/repo-structure`).
- Made three separate commits: ignore secrets and env template, folder structure, docs.
- Opened a pull request, merged it with a **merge commit**, and tagged `v0.0`.

**How**
```bash
git checkout -b chore/repo-structure
git add .gitignore .env.example
git commit -m "chore: ignore secrets and add env template"
git push -u origin chore/repo-structure
git tag -a v0.0 -m "Repo scaffolded"
git push --tags
```

**What I learned**
- Git does not track empty folders. A placeholder file such as `.gitkeep` makes a folder appear in the repo.
- `.env` goes into `.gitignore` before the first commit, and only `.env.example` is committed.
- A merge commit (not squash) keeps every small commit visible in the history.

---

## 2026-11-23: Session 1, Docker fundamentals

**Goal:** understand images, containers, ports and volumes by running them.

### Core ideas (in my own words)
- **Image:** a read-only package or recipe, such as `nginx` or `postgres:16`.
- **Container:** a running (or stopped) instance created from an image.
- **Port mapping** `-p HOST:CONTAINER`: the left number is my laptop, the right number is inside the container. In `-p 8081:80`, I open `localhost:8081` and reach port 80 in the container.
- **Volume:** storage managed by Docker that outlives the container.

### Commands I ran and what each part means

```bash
docker run -d --name web -p 8081:80 nginx
```
| Part | Meaning |
|---|---|
| `run` | create and start a container from an image |
| `-d` | detached, so it runs in the background |
| `--name web` | name the container `web` (names must be unique) |
| `-p 8081:80` | laptop port 8081 to container port 80 |
| `nginx` | the image (downloaded the first time) |

```bash
docker ps          # running containers
docker ps -a       # all containers, including stopped
docker logs web    # container output
docker exec -it web sh   # open a shell inside a running container
docker stop web
docker rm web
```

`exec -it`: `-i` keeps input open and `-t` gives a terminal. Together they let me type interactively.

### What broke and how I read it

| What I did | Error | What it meant | Fix |
|---|---|---|---|
| Ran `docker run --name web` again while `web` existed | `container name "/web" is already in use` | Container names are unique. The old container was left untouched. | `docker rm -f web` |
| Ran `docker run --name web` with no image | `requires at least 1 argument` | My typo: no image given. Docker rejected it before checking the name. | Add the image name |
| Started a second container with `-p 8081:80` | `Bind for 0.0.0.0:8081 failed: port is already allocated` | Host port 8081 was already held by the first container. | Use a different left-hand port, or stop the first |

**Extra finding:** a failed `docker run` still printed a container ID. The container `new` was **created but never started** and stayed in `docker ps -a` with status `Created`. Failed runs can leave leftovers that need `docker rm`.

**My predictions vs what happened**
- I predicted the duplicate name would "run again". Wrong: Docker refuses.
- I predicted the port conflict would error. Right.

---

## 2026-11-24: Session 1, Postgres and volumes

**Goal:** see why volumes exist by losing data, then keeping it.

### Command breakdown

```bash
docker run -d --name pg -e POSTGRES_PASSWORD=secret -p 5432:5432 postgres:16
docker exec -it pg psql -U postgres
```
| Part | Meaning |
|---|---|
| `-e POSTGRES_PASSWORD=secret` | `-e` sets an environment variable. The Postgres image reads this one to set the admin password. |
| `postgres:16` | image name and tag (version 16) |
| `psql` | Postgres's command-line client |
| `-U postgres` | log in as the user `postgres` (the default admin user) |

`postgres` appears twice, as the image name and as the database user. They are different things with the same name.

I expected Docker to create a new image. It actually **downloads** an existing image the first time and then creates a **container** from it.

### psql basics
```sql
CREATE TABLE notes (id SERIAL PRIMARY KEY, text TEXT);
INSERT INTO notes (text) VALUES ('hello');
SELECT * FROM notes;
```
`\dt` lists tables. `\q` quits. SQL lines end with a semicolon, and psql commands start with a backslash.

### Mistakes in psql
- **`/q` instead of `\q`:** the prompt changed from `postgres=#` to `postgres-#`. `-#` means psql thinks a statement is unfinished and is waiting for more. The backslash version exits.
- **`VALUES ("hello")` instead of `VALUES ('hello')`:** error `column "hello" does not exist`. In SQL, **single quotes are for text values** and **double quotes are for names** (columns, tables). Postgres read `"hello"` as a column name.

### The experiment

**Run 1: no volume.** Created `notes`, removed the container with `docker rm -f pg`, started a new one. `\dt` showed `Did not find any relations.` The data was gone.

**Run 2: with a named volume.**
```bash
docker run -d --name pg -e POSTGRES_PASSWORD=secret -p 5432:5432 \
  -v pgdata:/var/lib/postgresql/data postgres:16
```
Created `notes`, inserted a row, removed the container, started it again with the same command. `SELECT * FROM notes;` returned `1 | hello`. The data survived.

### Anonymous versus named volumes (what I actually found)
- `docker volume ls` showed two volumes with long random hex names. The Postgres image **always** creates a volume for its data folder. When I did not pass `-v`, Docker made an **anonymous** volume with a random name.
- Removing the container did not delete that anonymous volume, but the next container created a **new** anonymous volume and never reattached the old one. The old data was effectively orphaned. That is why the table "disappeared".
- A **named** volume (`pgdata`) can be found by name and reattached, so the data came back.

### Mount point
`-v pgdata:/var/lib/postgresql/data` has two sides:
- **Container side:** `/var/lib/postgresql/data` is where Postgres writes its files inside the container.
- **Host side:** `docker volume inspect pgdata` shows `Mountpoint: /var/lib/docker/volumes/pgdata/_data`. This is where Docker stores the files. On Windows it is inside Docker's hidden WSL2 Linux VM, not a normal folder, and I should not edit it by hand.

A **bind mount** is different: I choose a normal folder on my laptop (e.g. `-v "$(pwd)":/app`), so I can see and edit it directly. Volumes suit databases, and bind mounts suit code and config.

---

## 2026-12-01: Docker cleanup and volume commands

**Goal:** remove old experiment leftovers safely.

### What happened
```bash
docker volume rm jenkins_home n8n_data
```
- `jenkins_home`: `no such volume`, because it was already removed.
- `n8n_data`: `volume is in use`, naming an old n8n container.

**Lesson:** a **stopped** container still counts as using its volume. I had to delete the container first.

```bash
docker rm n8n modest_wescoff angry_maxwell admiring_jackson   # several names at once
docker volume rm n8n_data
docker ps -a --filter volume=n8n_data   # shows which containers use a volume
docker volume inspect pgdata
docker volume prune                      # removes unused anonymous volumes (asks first)
```
`docker volume ls` now shows only `pgdata`.

### Volume command notes
- A volume's "ID" is its **name**. Named volumes have the name I chose, and anonymous ones have random hex names. `docker volume rm NAME` works the same for both.
- `docker volume rm vol1 vol2` handles each name on its own, so one can succeed while another fails.
- Deleting a volume is permanent.
- Docker refuses to delete a volume in use. This is a safety feature.
- `docker compose down -v` also deletes volumes, so it needs care.

---

## 2026-11-24 onward: Git fixes

**Folder structure was missing from Git.** `git ls-files` showed no `infra/`, `n8n-workflows/` or `projects/` files.
- **Cause:** empty folders are not tracked, and some `.gitkeep` files were missing.
- **Also found:** a stray `.gitkeep` in the repo root, and a folder named `n8n-workflow` (typo, no "s").
- **Fix plan:** a branch `chore/folder-structure`, `rmdir` the typo folder, remove the root `.gitkeep`, create the right folders with `.gitkeep` files, commit as `chore: add folder structure`.

**Duplicate commit message:** `git log` showed two commits with the same message. I left it alone, because rewriting pushed history is a bad habit.

**Branches:** one branch per piece of work, not per day. Delete after merging.

---

## Decisions made

| Decision | Reason |
|---|---|
| Use Playwright for both API and UI tests instead of Newman | One framework, one set of reports, one Jenkins setup, and the code is easy to review in Git |
| Newman is a Postman collection runner for the command line | Useful to know and may be added later as a comparison |
| Use GitHub Issues instead of Jira | Free, with a good API |
| Use a hosted free LLM tier for AI projects, not a local model | 8 GB RAM is too small for comfortable local models |
| Cap Docker memory with `.wslconfig` | Keeps Windows usable on 8 GB |

---

## What I can now explain
1. The difference between an image and a container.
2. Which side of `-p 8081:80` is the laptop and which is the container.
3. Why a database table disappears without a named volume, and why it survives with one.
4. What `-d`, `--name`, `-e`, `-p`, `-v`, `exec -it` and `-U` do.
5. How to read three common Docker errors (name in use, port already allocated, missing argument).
6. Why `docker volume rm` fails for a stopped container.
7. What a mount point is and how a volume differs from a bind mount.
8. Single versus double quotes in SQL.

## Still unclear (parking lot)
- Where volume files really live on Windows, inside the WSL2 VM.
- How a compose file replaces these manual `docker run` commands. This is next.

## Next
Session 2: write `docker-compose.yml` with Postgres and n8n together, and understand every line.
