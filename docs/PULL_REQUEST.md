# Pull Request: как создать и как работать (практическая работа 15)

Pull Request (PR) — запрос на слияние изменений из рабочей ветки в основную (`main`). В нём коллеги смотрят код, оставляют комментарии, а GitHub Actions автоматически запускает тесты и сборку.

## Порядок работы (команды)
```bash
git checkout main && git pull                    # актуальная основная ветка
git checkout -b feature/seo                      # новая рабочая ветка
# ... вносим изменения ...
git add .
git commit -m "seo: robots.txt, sitemap.xml и метатеги"
git push -u origin feature/seo                   # отправляем ветку на GitHub
```
1. Открыть репозиторий на GitHub → появится жёлтая плашка **Compare & pull request** (или вкладка **Pull requests → New pull request**).
2. Выбрать: base — `main`, compare — `feature/seo`. Заполнить заголовок и описание (что сделано и как проверить).
3. Нажать **Create pull request**. Workflow `Test and Build Docker Image` запустится автоматически (триггер `pull_request`): задача `test` выполнит `npm test`, задача `build` соберёт Docker-образ (без публикации — публикация только при push в `main`).
4. Дождаться зелёной отметки ✓ у PR. Если красная ✗ — открыть **Details**, найти упавший шаг в журнале, исправить, сделать новый коммит в ту же ветку (PR обновится сам).
5. Нажать **Merge pull request → Confirm merge**. Ветку можно удалить (**Delete branch**). После слияния push в `main` запустит workflow ещё раз и опубликует образ в GHCR.
6. Локально: `git checkout main && git pull`.

Через консоль (GitHub CLI): `gh pr create --base main --head feature/seo --title "..." --body "..."`, слияние — `gh pr merge --merge`.

## Скриншоты для отчёта (сделайте на своём репозитории)
- [ ] страница создания PR (Open a pull request);
- [ ] открытый PR с зелёной проверкой Actions;
- [ ] журнал задач `test` и `build` внутри PR;
- [ ] PR после слияния (Merged) и обновлённая вкладка Packages.
Сохраните их в `Скрины_64-66/` и приложите к отчёту.
