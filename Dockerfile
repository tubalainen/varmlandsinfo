FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    TZ=Europe/Stockholm \
    DATA_DIR=/data \
    PUID=1000 \
    PGID=1000

# Debians säkerhetsuppdateringar vid varje bygge, även när basimagen inte hunnit byggas om (#91)
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*

WORKDIR /app
# Låsta versioner av alla beroenden (constraints.txt), även indirekta
COPY app/requirements.txt app/constraints.txt ./
# pip behövs bara vid bygget och tas sedan bort, så att dess sårbarheter inte finns i den körande containern (#124)
RUN pip install --no-cache-dir -r requirements.txt -c constraints.txt \
 && pip uninstall -y pip

COPY app/ .
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

# Hämtad data sparas här och monteras från värden (se docker-compose.yaml)
RUN mkdir -p /data
VOLUME ["/data"]

EXPOSE 8080
HEALTHCHECK --interval=60s --timeout=5s --start-period=20s \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/api/health', timeout=4)"

# Entrypointen startar som root bara för att ge /data rätt ägare och byter sedan till PUID:PGID
ENTRYPOINT ["docker-entrypoint.sh"]
# Ingen åtkomstlogg: besökarnas IP-adresser ska inte sparas i loggen. Appens egen logg finns kvar.
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080", "--proxy-headers", "--no-access-log"]
